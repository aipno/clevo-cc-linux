#include <QtTest>

#include "hardware.h"
#include "i18n.h"
#include "parsing.h"

#include <optional>

class UiLogicTest final : public QObject
{
    Q_OBJECT

private slots:
    void curveParsesPointsAndMetadata();
    void curveRejectsInvalidInput();
    void keyboardNormalisesGrid();
    void keyboardUnavailableIsExplicit();
    void pactlVolumeParsing();
    void wpctlVolumeParsing();
    void pciNamesAreCleaned();
    void nvidiaTelemetryParses();
    void nvidiaTelemetryHandlesMissingFields();
    void rc6BusyPercentUsesResidencyDelta();
    void powerParsesJsonAndDefaults();
    void i18nKeysMatch();
};

void UiLogicTest::curveParsesPointsAndMetadata()
{
    const auto curve = parsing::parseCurve(QJsonValue(QStringLiteral(
        "{\"fan_count\":2,\"init_mode\":0,\"kb_type\":38,"
        "\"cpu\":[[40,30],[60,30],[80,68],[100,100]],"
        "\"gpu1\":[[40,30],[60,30],[80,68],[99,100]],"
        "\"gpu2\":[]}")));
    QVERIFY(curve.has_value());
    QCOMPARE(curve->value(QStringLiteral("fan_count")).toInt(), 2);
    const QVariantList cpu = curve->value(QStringLiteral("cpu")).toList();
    QCOMPARE(cpu.size(), 4);
    QCOMPARE(cpu.at(2).toList().at(0).toInt(), 80);
    QCOMPARE(cpu.at(2).toList().at(1).toInt(), 68);
    QVERIFY(curve->value(QStringLiteral("gpu2")).toList().isEmpty());
}

void UiLogicTest::curveRejectsInvalidInput()
{
    QVERIFY(!parsing::parseCurve(QJsonValue(QString())).has_value());
    QVERIFY(!parsing::parseCurve(QJsonValue(QStringLiteral("not json"))).has_value());
    QVERIFY(!parsing::parseCurve(QJsonValue()).has_value());
}

void UiLogicTest::keyboardNormalisesGrid()
{
    QJsonArray keys;
    for (int row = 0; row < 6; ++row) {
        QJsonArray entries;
        for (int column = 0; column < 20; ++column)
            entries.append(QJsonArray{0, 255, 0});
        keys.append(entries);
    }
    QJsonObject payload{
        {QStringLiteral("available"), true},
        {QStringLiteral("writable"), true},
        {QStringLiteral("backend"), QStringLiteral("acpi-dchu")},
        {QStringLiteral("mode"), QStringLiteral("static")},
        {QStringLiteral("modes"), QJsonArray{QStringLiteral("off"), QStringLiteral("static")}},
        {QStringLiteral("brightness"), 100},
        {QStringLiteral("keys"), keys},
    };

    const QVariantMap state = parsing::parseKeyboard(QJsonValue(payload));
    QVERIFY(state.value(QStringLiteral("available")).toBool());
    QCOMPARE(state.value(QStringLiteral("backend")).toString(), QStringLiteral("acpi-dchu"));
    const QVariantList rows = state.value(QStringLiteral("keys")).toList();
    QCOMPARE(rows.size(), 6);
    QCOMPARE(rows.at(0).toList().size(), 20);
    QCOMPARE(rows.at(0).toList().at(0).toList().at(1).toInt(), 255);
}

void UiLogicTest::keyboardUnavailableIsExplicit()
{
    const QVariantMap state = parsing::parseKeyboard(QJsonValue());
    QVERIFY(!state.value(QStringLiteral("available")).toBool());
    QVERIFY(!state.value(QStringLiteral("writable")).toBool());
    QCOMPARE(state.value(QStringLiteral("backend")).toString(), QStringLiteral("none"));
    QCOMPARE(state.value(QStringLiteral("mode")).toString(), QStringLiteral("off"));
}

void UiLogicTest::pactlVolumeParsing()
{
    const std::optional<int> percent =
        hardware::parsePactlVolume(QStringLiteral("Volume: front-left: 32768 /  50% / -18.06 dB"));
    QVERIFY(percent.has_value());
    QCOMPARE(*percent, 50);
    QVERIFY(!hardware::parsePactlVolume(QStringLiteral("no volume here")).has_value());
}

void UiLogicTest::wpctlVolumeParsing()
{
    const std::optional<int> normal = hardware::parseWpctlVolume(QStringLiteral("Volume: 0.42"));
    QVERIFY(normal.has_value());
    QCOMPARE(*normal, 42);
    const std::optional<int> muted =
        hardware::parseWpctlVolume(QStringLiteral("Volume: 0.42 [MUTED]"));
    QVERIFY(muted.has_value());
    QCOMPARE(*muted, 42);
    QVERIFY(!hardware::parseWpctlVolume(QStringLiteral("Volume: n/a")).has_value());
}

void UiLogicTest::pciNamesAreCleaned()
{
    QCOMPARE(hardware::cleanPciName(QStringLiteral(
                 "01:00.0 VGA compatible controller: NVIDIA Corporation "
                 "AD107M [GeForce RTX 4050 Max-Q / Mobile] (rev a1)")),
             QStringLiteral("AD107M [GeForce RTX 4050 Max-Q / Mobile]"));
    QCOMPARE(hardware::cleanPciName(QStringLiteral(
                 "00:02.0 VGA compatible controller: Intel Corporation "
                 "Raptor Lake-P [UHD Graphics] (rev 04)")),
             QStringLiteral("Raptor Lake-P [UHD Graphics]"));
}

void UiLogicTest::nvidiaTelemetryParses()
{
    const auto gpu = hardware::parseNvidiaSmi(QStringLiteral(
        "NVIDIA GeForce RTX 4060 Laptop GPU, 620.70.06, 12, 1024, 8188, "
        "210, 405, 3105, 58.44, 1.79, 115.00, P8\n"));
    QVERIFY(gpu.has_value());
    QCOMPARE(gpu->name, QStringLiteral("NVIDIA GeForce RTX 4060 Laptop GPU"));
    QCOMPARE(gpu->driver, QStringLiteral("620.70.06"));
    QCOMPARE(gpu->pstate, QStringLiteral("P8"));
    QCOMPARE(gpu->utilization.value_or(-1), 12);
    QCOMPARE(gpu->memoryUsedMb.value_or(-1), 1024);
    QCOMPARE(gpu->memoryTotalMb.value_or(-1), 8188);
    QCOMPARE(gpu->clockMhz.value_or(-1), 210);
    QCOMPARE(gpu->memoryClockMhz.value_or(-1), 405);
    QCOMPARE(gpu->maxClockMhz.value_or(-1), 3105);
    QCOMPARE(gpu->tempC.value_or(-1), 58);
    QVERIFY(gpu->powerW.has_value());
    QVERIFY(qAbs(*gpu->powerW - 1.79) < 0.001);
    QVERIFY(gpu->powerLimitW.has_value());
    QVERIFY(qAbs(*gpu->powerLimitW - 115.0) < 0.001);

    // GPU names containing commas are quoted by nvidia-smi.
    const auto quoted = hardware::parseNvidiaSmi(QStringLiteral(
        "\"NVIDIA GeForce RTX 4090, Laptop GPU\", 620.70.06, 0, 35, 8188, "
        "210, 405, 3105, 58, 1.79, [N/A], P8\n"));
    QVERIFY(quoted.has_value());
    QCOMPARE(quoted->name, QStringLiteral("NVIDIA GeForce RTX 4090, Laptop GPU"));
    QVERIFY(!quoted->powerLimitW.has_value());
}

void UiLogicTest::nvidiaTelemetryHandlesMissingFields()
{
    const auto gpu = hardware::parseNvidiaSmi(QStringLiteral(
        "NVIDIA GeForce RTX 4060 Laptop GPU, 620.70.06, [N/A], 35, 8188, "
        "[N/A], [N/A], [N/A], [N/A], [N/A], [N/A], [N/A]\n"));
    QVERIFY(gpu.has_value());
    QVERIFY(!gpu->utilization.has_value());
    QVERIFY(gpu->memoryUsedMb.has_value());
    QCOMPARE(*gpu->memoryUsedMb, 35);
    QVERIFY(!gpu->clockMhz.has_value());
    QVERIFY(!gpu->tempC.has_value());
    QVERIFY(!gpu->powerW.has_value());
    QVERIFY(!gpu->powerLimitW.has_value());
    QVERIFY(gpu->pstate.isEmpty());

    QVERIFY(!hardware::parseNvidiaSmi(QString()).has_value());
    QVERIFY(!hardware::parseNvidiaSmi(QStringLiteral("No devices were found")).has_value());
}

void UiLogicTest::rc6BusyPercentUsesResidencyDelta()
{
    using hardware::Rc6Sample;
    // The residency counter is monotonic since boot, so the first poll has no
    // interval to report.
    QVERIFY(!hardware::rc6BusyPercent(std::nullopt, Rc6Sample{1000, 5000}));

    // 1500 ms of RC6 in a 5000 ms interval means the engine was awake for 70 %.
    const std::optional<int> busy =
        hardware::rc6BusyPercent(Rc6Sample{1000, 2000}, Rc6Sample{2500, 7000});
    QVERIFY(busy.has_value());
    QCOMPARE(*busy, 70);

    QCOMPARE(*hardware::rc6BusyPercent(Rc6Sample{0, 0}, Rc6Sample{2000, 2000}), 0);
    // A stalled counter reads as never idle.
    QCOMPARE(*hardware::rc6BusyPercent(Rc6Sample{500, 1000}, Rc6Sample{500, 3000}), 100);

    // Driver resets and empty intervals must not produce bogus percentages.
    QVERIFY(!hardware::rc6BusyPercent(Rc6Sample{4000, 5000}, Rc6Sample{0, 7000}));
    QVERIFY(!hardware::rc6BusyPercent(Rc6Sample{100, 7000}, Rc6Sample{200, 7000}));
}

void UiLogicTest::powerParsesJsonAndDefaults()
{
    const QVariantMap empty = parsing::parsePower(QJsonValue());
    QVERIFY(!empty.value(QStringLiteral("available")).toBool());
    QVERIFY(empty.value(QStringLiteral("batteries")).toList().isEmpty());
    QVERIFY(empty.value(QStringLiteral("platform_profile"))
                .toMap()
                .contains(QStringLiteral("choices")));

    const QVariantMap power = parsing::parsePower(QJsonValue(QStringLiteral(
        "{\"available\":true,\"ac_online\":false,\"batteries\":[{\"name\":\"BAT0\"}]}")));
    QVERIFY(power.value(QStringLiteral("available")).toBool());
    QVERIFY(!power.value(QStringLiteral("ac_online")).toBool());
    QCOMPARE(power.value(QStringLiteral("batteries")).toList().size(), 1);
}

void UiLogicTest::i18nKeysMatch()
{
    const auto &catalogs = i18n::catalogs();
    QVERIFY(catalogs.contains(QStringLiteral("en")));
    QVERIFY(catalogs.contains(QStringLiteral("zh")));
    QCOMPARE(catalogs.value(QStringLiteral("en")).keys(),
             catalogs.value(QStringLiteral("zh")).keys());
    QVERIFY(!i18n::text(QStringLiteral("en"), QStringLiteral("app.title")).isEmpty());
}

QTEST_GUILESS_MAIN(UiLogicTest)

#include "tst_logic.moc"
