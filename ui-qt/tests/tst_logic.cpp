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
