#include "parsing.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QtMath>

namespace {

int jsonInt(const QJsonValue &value, int fallback = 0)
{
    if (value.isDouble())
        return value.toInt(fallback);
    if (value.isString()) {
        bool ok = false;
        const int number = value.toString().toInt(&ok);
        return ok ? number : fallback;
    }
    if (value.isBool())
        return value.toBool() ? 1 : 0;
    return fallback;
}

double jsonDouble(const QJsonValue &value)
{
    if (value.isDouble())
        return value.toDouble();
    if (value.isString()) {
        bool ok = false;
        const double number = value.toString().toDouble(&ok);
        return ok ? number : 0.0;
    }
    return 0.0;
}

int clampChannel(double value)
{
    return qBound(0, qRound(value), 255);
}

std::optional<QVariantList> rgbFrom(const QJsonValue &value)
{
    if (!value.isArray())
        return std::nullopt;
    const QJsonArray array = value.toArray();
    if (array.size() < 3)
        return std::nullopt;
    return QVariantList{clampChannel(jsonDouble(array.at(0))),
                        clampChannel(jsonDouble(array.at(1))),
                        clampChannel(jsonDouble(array.at(2)))};
}

bool jsonObject(const QJsonValue &raw, QJsonObject *object)
{
    if (raw.isObject()) {
        *object = raw.toObject();
        return true;
    }
    if (!raw.isString())
        return false;
    const QString text = raw.toString().trimmed();
    if (text.isEmpty())
        return false;
    QJsonParseError error{};
    const QJsonDocument document = QJsonDocument::fromJson(text.toUtf8(), &error);
    if (error.error != QJsonParseError::NoError || !document.isObject())
        return false;
    *object = document.object();
    return true;
}

QVariantMap parseCurveObject(const QJsonObject &object)
{
    QVariantMap curve;
    curve.insert(QStringLiteral("fan_count"), jsonInt(object.value(QStringLiteral("fan_count"))));
    curve.insert(QStringLiteral("init_mode"), jsonInt(object.value(QStringLiteral("init_mode"))));
    curve.insert(QStringLiteral("kb_type"), jsonInt(object.value(QStringLiteral("kb_type"))));
    const QStringList channels{QStringLiteral("cpu"), QStringLiteral("gpu1"), QStringLiteral("gpu2")};
    for (const QString &channel : channels) {
        QVariantList points;
        const QJsonArray rawPoints = object.value(channel).toArray();
        for (const QJsonValue &pointValue : rawPoints) {
            if (!pointValue.isArray())
                continue;
            const QJsonArray point = pointValue.toArray();
            if (point.size() < 2)
                continue;
            points.append(QVariant(QVariantList{jsonInt(point.at(0)), jsonInt(point.at(1))}));
        }
        curve.insert(channel, QVariant(points));
    }
    return curve;
}

QVariantList defaultModes()
{
    return QVariantList{QStringLiteral("off"), QStringLiteral("static")};
}

} // namespace

namespace parsing {

std::optional<QVariantMap> parseCurve(const QJsonValue &raw)
{
    QJsonObject object;
    if (!jsonObject(raw, &object))
        return std::nullopt;
    return parseCurveObject(object);
}

QVariantMap parseKeyboard(const QJsonValue &raw)
{
    QJsonObject object;
    if (!jsonObject(raw, &object))
        object = QJsonObject{};

    QVariantList keys;
    const QJsonArray rawKeys = object.value(QStringLiteral("keys")).toArray();
    for (int row = 0; row < rawKeys.size() && row < 6; ++row) {
        const QJsonValue rowValue = rawKeys.at(row);
        if (!rowValue.isArray())
            continue;
        const QJsonArray rawRow = rowValue.toArray();
        QVariantList normalised;
        for (int column = 0; column < rawRow.size() && column < 20; ++column) {
            const std::optional<QVariantList> colour = rgbFrom(rawRow.at(column));
            normalised.append(colour ? QVariant(*colour) : QVariant(QVariantList{0, 0, 0}));
        }
        keys.append(QVariant(normalised));
    }

    QVariantMap state;
    state.insert(QStringLiteral("available"), object.value(QStringLiteral("available")).toBool(false));
    state.insert(QStringLiteral("writable"), object.value(QStringLiteral("writable")).toBool(false));

    const QJsonValue firmware = object.value(QStringLiteral("firmware_kb_type"));
    state.insert(QStringLiteral("firmware_kb_type"),
                 firmware.isUndefined() || firmware.isNull() ? QVariant() : QVariant(jsonInt(firmware)));

    QString backend = object.value(QStringLiteral("backend")).toString();
    state.insert(QStringLiteral("backend"), backend.isEmpty() ? QStringLiteral("none") : backend);
    state.insert(QStringLiteral("reason"), object.value(QStringLiteral("reason")).toString());

    const QJsonValue vendor = object.value(QStringLiteral("vendor_id"));
    const QJsonValue product = object.value(QStringLiteral("product_id"));
    state.insert(QStringLiteral("vendor_id"), vendor.isUndefined() || vendor.isNull() ? QVariant() : vendor.toVariant());
    state.insert(QStringLiteral("product_id"), product.isUndefined() || product.isNull() ? QVariant() : product.toVariant());

    QString mode = object.value(QStringLiteral("mode")).toString();
    state.insert(QStringLiteral("mode"), mode.isEmpty() ? QStringLiteral("off") : mode);

    QVariantList modes;
    const QJsonArray rawModes = object.value(QStringLiteral("modes")).toArray();
    for (const QJsonValue &modeValue : rawModes)
        modes.append(modeValue.toString());
    state.insert(QStringLiteral("modes"), QVariant(modes.isEmpty() ? defaultModes() : modes));

    state.insert(QStringLiteral("brightness"), jsonInt(object.value(QStringLiteral("brightness"))));
    state.insert(QStringLiteral("keys"), QVariant(keys));
    return state;
}

QVariantMap parsePower(const QJsonValue &raw)
{
    QVariantMap empty;
    empty.insert(QStringLiteral("available"), false);
    empty.insert(QStringLiteral("ac_online"), QVariant());
    empty.insert(QStringLiteral("batteries"), QVariantList{});
    QVariantMap platform;
    platform.insert(QStringLiteral("driver"), QVariant());
    platform.insert(QStringLiteral("current"), QVariant());
    platform.insert(QStringLiteral("choices"), QVariantList{});
    platform.insert(QStringLiteral("reason"), QVariant());
    empty.insert(QStringLiteral("platform_profile"), platform);
    empty.insert(QStringLiteral("errors"), QVariantList{});

    if (raw.isObject())
        return raw.toObject().toVariantMap();
    if (!raw.isString())
        return empty;

    const QString text = raw.toString().trimmed();
    if (text.isEmpty())
        return empty;
    QJsonParseError error{};
    const QJsonDocument document = QJsonDocument::fromJson(text.toUtf8(), &error);
    if (error.error != QJsonParseError::NoError || !document.isObject())
        return empty;
    return document.object().toVariantMap();
}

QVariantMap emptyUsage()
{
    QVariantMap usage;
    usage.insert(QStringLiteral("cpu_percent"), 0);
    usage.insert(QStringLiteral("cpu_temp_c"), QVariant());
    usage.insert(QStringLiteral("cpu_freq_mhz"), QVariant());
    usage.insert(QStringLiteral("cpu_max_mhz"), QVariant());
    usage.insert(QStringLiteral("cpu_model"), QString());
    usage.insert(QStringLiteral("gpu_percent"), QVariant());
    usage.insert(QStringLiteral("gpu_temp_c"), QVariant());
    usage.insert(QStringLiteral("gpu_freq_mhz"), QVariant());
    usage.insert(QStringLiteral("gpu_names"), QVariantList{});
    usage.insert(QStringLiteral("gpu_available"), false);
    QVariantMap gpu;
    gpu.insert(QStringLiteral("available"), false);
    gpu.insert(QStringLiteral("name"), QString());
    gpu.insert(QStringLiteral("driver"), QString());
    gpu.insert(QStringLiteral("pstate"), QString());
    gpu.insert(QStringLiteral("percent"), QVariant());
    gpu.insert(QStringLiteral("memory_used_mb"), QVariant());
    gpu.insert(QStringLiteral("memory_total_mb"), QVariant());
    gpu.insert(QStringLiteral("memory_percent"), QVariant());
    gpu.insert(QStringLiteral("clock_mhz"), QVariant());
    gpu.insert(QStringLiteral("memory_clock_mhz"), QVariant());
    gpu.insert(QStringLiteral("max_clock_mhz"), QVariant());
    gpu.insert(QStringLiteral("temp_c"), QVariant());
    gpu.insert(QStringLiteral("power_w"), QVariant());
    gpu.insert(QStringLiteral("power_limit_w"), QVariant());
    usage.insert(QStringLiteral("gpu"), gpu);
    QVariantMap integrated;
    integrated.insert(QStringLiteral("available"), false);
    integrated.insert(QStringLiteral("name"), QString());
    integrated.insert(QStringLiteral("percent"), QVariant());
    integrated.insert(QStringLiteral("clock_mhz"), QVariant());
    integrated.insert(QStringLiteral("max_clock_mhz"), QVariant());
    usage.insert(QStringLiteral("integrated_gpu"), integrated);
    usage.insert(QStringLiteral("memory_percent"), 0);
    usage.insert(QStringLiteral("memory_total_mb"), 0);
    usage.insert(QStringLiteral("swap_percent"), 0);
    usage.insert(QStringLiteral("disks"), QVariantList{});
    QVariantMap locks;
    locks.insert(QStringLiteral("caps"), QVariant());
    locks.insert(QStringLiteral("num"), QVariant());
    locks.insert(QStringLiteral("scroll"), QVariant());
    usage.insert(QStringLiteral("locks"), locks);
    QVariantMap backlight;
    backlight.insert(QStringLiteral("percent"), 0);
    backlight.insert(QStringLiteral("available"), false);
    backlight.insert(QStringLiteral("writable"), false);
    backlight.insert(QStringLiteral("device"), QString());
    backlight.insert(QStringLiteral("tool"), QString());
    usage.insert(QStringLiteral("backlight"), backlight);
    QVariantMap volume;
    volume.insert(QStringLiteral("percent"), 0);
    volume.insert(QStringLiteral("muted"), false);
    volume.insert(QStringLiteral("available"), false);
    volume.insert(QStringLiteral("writable"), false);
    volume.insert(QStringLiteral("tool"), QString());
    usage.insert(QStringLiteral("volume"), volume);
    return usage;
}

} // namespace parsing
