#include "i18n.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QtGlobal>

namespace {

QMap<QString, QVariantMap> loadCatalogs()
{
    QMap<QString, QVariantMap> result;
    QFile file(QStringLiteral(":/i18n.json"));
    if (!file.open(QIODevice::ReadOnly)) {
        qWarning("i18n.json is missing from the Qt resources");
        return result;
    }

    QJsonParseError error{};
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !document.isObject()) {
        qWarning("i18n.json: %s", qPrintable(error.errorString()));
        return result;
    }

    const QJsonObject root = document.object();
    for (auto it = root.constBegin(); it != root.constEnd(); ++it) {
        if (it.value().isObject())
            result.insert(it.key(), it.value().toObject().toVariantMap());
    }

    if (result.value(QStringLiteral("en")).keys() != result.value(QStringLiteral("zh")).keys())
        qFatal("i18n.json: en and zh keys must match");
    return result;
}

} // namespace

namespace i18n {

const QMap<QString, QVariantMap> &catalogs()
{
    static const QMap<QString, QVariantMap> catalog = loadCatalogs();
    return catalog;
}

QString text(const QString &language, const QString &key)
{
    const QVariantMap catalog = catalogs().value(language);
    return catalog.value(key, key).toString();
}

} // namespace i18n
