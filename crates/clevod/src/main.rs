//! `clevod` entry point.
//!
//! Usage:
//! ```text
//! clevod [--mock <fixture>] [--config <path>] [--no-poll]
//! ```
//!
//! With `--mock`, the daemon serves a replayed fixture instead of real hardware
//! and never writes. This makes the D-Bus surface testable offline and is the
//! safe default when no machine is present.

use std::path::PathBuf;
use std::process::ExitCode;
use std::sync::Arc;

use clap::Parser;
use tracing::{info, warn};

use clevo_transport::{
    AcpiCallTransport, AcpiKeyboard, DriverTransport, HidKeyboard, Keyboard, MockTransport,
    Transport, TransportKind,
};
use clevod::dbus::CcDaemon;
use clevod::{config, DBUS_NAME, DBUS_PATH};

/// Firmware keyboard types whose EC accepts the RGB15 command-103 path.
///
/// 6 is the COLORFUL P15 23 RGB15 type, 22 is the vendor's other RGB15 variant,
/// and 38 (`0x26`) is the COLORFUL P16 24 type verified on 2026-11-06 against
/// the same `SCMD(0x67)` DSDT handler.
fn acpi_keyboard_type_supported(kb_type: Option<u8>) -> bool {
    matches!(kb_type, Some(6 | 22 | 38))
}

#[derive(Debug, Parser)]
#[command(name = "clevod", version, about = "Clevo control-center daemon")]
struct Args {
    /// Replay a recorded fixture instead of touching hardware.
    #[arg(long)]
    mock: Option<PathBuf>,

    /// Prefer the `clevo-cc` kernel driver sysfs backend (read/write).
    ///
    /// This is the enabled write path. If the module is not bound, the daemon
    /// falls back to the read-only `acpi_call` backend when available.
    #[arg(long)]
    driver: bool,

    /// Configuration file path.
    #[arg(long, default_value_os_t = config::default_path())]
    config: PathBuf,

    /// Bind to the per-user session bus instead of the system bus (testing).
    #[arg(long)]
    session_bus: bool,

    /// Poll interval in milliseconds.
    #[arg(long, default_value_t = 2000)]
    interval_ms: u64,

    /// Do not start the background poll loop.
    #[arg(long)]
    no_poll: bool,
}

fn select_driver_transport(
    driver: DriverTransport,
    acpi_call_available: bool,
) -> Box<dyn Transport> {
    if driver.writable() {
        return Box::new(driver);
    }
    if acpi_call_available {
        warn!("clevo-cc kernel driver is not bound; falling back to read-only acpi_call");
        return Box::new(AcpiCallTransport::new());
    }
    warn!(
        "clevo-cc kernel driver is not bound and /proc/acpi/call is absent; hardware reads will fail"
    );
    Box::new(driver)
}

fn build_transport(args: &Args) -> Result<Box<dyn Transport>, String> {
    if let Some(path) = &args.mock {
        let text = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
        let mock = MockTransport::from_fixture_str(&text)
            .map_err(|e| format!("{}: {e}", path.display()))?;
        return Ok(Box::new(mock));
    }

    if args.driver {
        if !cfg!(target_os = "linux") {
            return Err("the driver backend is Linux-only".into());
        }
        return Ok(select_driver_transport(
            DriverTransport::new(),
            std::path::Path::new("/proc/acpi/call").exists(),
        ));
    }

    if cfg!(target_os = "linux") {
        Ok(Box::new(AcpiCallTransport::new()))
    } else {
        Err("real hardware transport is Linux-only; use --mock".into())
    }
}

/// Discover the USB HID keyboard controller, if the machine has one.
fn discover_hid_keyboard() -> Option<Box<dyn Keyboard>> {
    match HidKeyboard::discover() {
        Ok(Some(keyboard)) => {
            info!("ITE 048d:8910 keyboard RGB controller found");
            Some(Box::new(keyboard) as Box<dyn Keyboard>)
        }
        Ok(None) => {
            warn!("no compatible keyboard RGB controller found; RGB controls disabled");
            None
        }
        Err(err) => {
            warn!(%err, "could not probe keyboard RGB controller; RGB controls disabled");
            None
        }
    }
}

#[tokio::main]
async fn main() -> ExitCode {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| tracing_subscriber::EnvFilter::new("info")),
        )
        .init();

    let args = Args::parse();

    let transport = match build_transport(&args) {
        Ok(t) => t,
        Err(err) => {
            eprintln!("error: {err}");
            return ExitCode::FAILURE;
        }
    };
    // The ACPI-DCHU keyboard sysfs node only exists when the kernel driver is
    // bound. With `--driver` falling back to acpi_call, this stays false so the
    // daemon probes the USB HID controller instead.
    let driver_backend = transport.kind() == TransportKind::Driver;

    let cfg = match config::load(&args.config) {
        Ok(c) => c,
        Err(err) => {
            warn!("{err}; using defaults");
            config::Config::default()
        }
    };

    // Persist only when the hardware is real. A `--mock` run replays a fixture
    // and must not write user choices into the live config: they would be
    // re-applied to the EC by the next real daemon start.
    let persist_path = if args.mock.is_some() {
        info!("mock transport: configuration persistence disabled");
        None
    } else {
        Some(args.config.clone())
    };
    let service = clevod::Service::new(transport).with_config_path(persist_path);
    let firmware_curve = service.read_curve().ok();
    let firmware_keyboard_type = firmware_curve.as_ref().map(|curve| curve.kb_type);
    if let Some(curve) = firmware_curve {
        service.set_keyboard_firmware_type(Some(curve.kb_type));
        info!(
            kb_type = curve.kb_type,
            "firmware keyboard capability detected"
        );
    } else {
        service.set_keyboard_firmware_type(None);
    }
    let keyboard = if args.mock.is_some() {
        None
    } else if driver_backend && acpi_keyboard_type_supported(firmware_keyboard_type) {
        match AcpiKeyboard::discover() {
            Ok(Some(keyboard)) => {
                info!(path = %keyboard.snapshot().info.path, "ACPI-DCHU RGB15 keyboard backend found");
                Some(Box::new(keyboard) as Box<dyn Keyboard>)
            }
            Ok(None) => {
                warn!(
                    "firmware advertises RGB15 but the clevo-cc keyboard_rgb sysfs node is missing"
                );
                discover_hid_keyboard()
            }
            Err(err) => {
                warn!(%err, "could not probe ACPI-DCHU keyboard RGB backend");
                discover_hid_keyboard()
            }
        }
    } else {
        discover_hid_keyboard()
    };
    let service = Arc::new(service.with_keyboard(keyboard));
    info!(
        kind = ?service.kind(),
        writable = service.writable(),
        config = %args.config.display(),
        "clevod starting"
    );

    for failure in service.apply_saved(&cfg) {
        warn!("could not re-apply saved setting: {failure}");
    }

    if !args.no_poll {
        let service = Arc::clone(&service);
        let interval = std::time::Duration::from_millis(args.interval_ms);
        tokio::spawn(async move {
            let mut ticker = tokio::time::interval(interval);
            ticker.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
            loop {
                ticker.tick().await;
                let poll = Arc::clone(&service);
                match tokio::task::spawn_blocking(move || poll.poll_fan()).await {
                    Ok(Err(err)) => warn!("fan poll failed: {err}"),
                    Err(err) => warn!("fan poll task failed: {err}"),
                    _ => {}
                }
            }
        });
    }

    let daemon = CcDaemon::new(service);
    let builder = if args.session_bus {
        zbus::connection::Builder::session()
    } else {
        zbus::connection::Builder::system()
    };
    let connection = match builder {
        Ok(builder) => match builder.name(DBUS_NAME) {
            Ok(builder) => match builder.serve_at(DBUS_PATH, daemon) {
                Ok(builder) => builder.build().await,
                Err(err) => Err(err),
            },
            Err(err) => Err(err),
        },
        Err(err) => Err(err),
    };

    let _connection = match connection {
        Ok(c) => c,
        Err(err) => {
            eprintln!("error: could not take {DBUS_NAME} on the bus: {err}");
            return ExitCode::FAILURE;
        }
    };

    info!("serving {DBUS_NAME} at {DBUS_PATH}");

    if tokio::signal::ctrl_c().await.is_ok() {
        info!("interrupted, shutting down");
    }

    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::{acpi_keyboard_type_supported, select_driver_transport};
    use clevo_transport::{DriverTransport, TransportKind};

    #[test]
    fn supported_acpi_keyboard_types_include_p16_24() {
        for kb_type in [Some(6), Some(22), Some(38)] {
            assert!(acpi_keyboard_type_supported(kb_type), "{kb_type:?}");
        }
        assert!(!acpi_keyboard_type_supported(Some(1)));
        assert!(!acpi_keyboard_type_supported(None));
    }

    #[test]
    fn unbound_driver_falls_back_to_acpi_call() {
        let root =
            std::env::temp_dir().join(format!("clevo-main-transport-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        std::fs::create_dir_all(&root).unwrap();

        // An empty platform directory is what an unbound module looks like.
        let driver = DriverTransport::with_platform_path(&root);
        assert_eq!(
            select_driver_transport(driver.clone(), true).kind(),
            TransportKind::AcpiCall
        );
        // Without acpi_call there is nothing to fall back to, but the daemon
        // must still start so power/battery reporting and `doctor` keep working.
        assert_eq!(
            select_driver_transport(driver, false).kind(),
            TransportKind::Driver
        );

        // Once the driver contract exists, it wins even when acpi_call exists.
        std::fs::write(root.join("fan_mode"), "auto\n").unwrap();
        std::fs::write(root.join("perf_mode"), "unknown\n").unwrap();
        let driver = DriverTransport::with_platform_path(&root);
        assert_eq!(
            select_driver_transport(driver, true).kind(),
            TransportKind::Driver
        );
        std::fs::remove_dir_all(root).unwrap();
    }
}
