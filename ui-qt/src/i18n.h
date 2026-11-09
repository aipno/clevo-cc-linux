#pragma once

#include <QMap>
#include <QString>
#include <QVariantMap>

namespace i18n {

const QMap<QString, QVariantMap> &catalogs();
QString text(const QString &language, const QString &key);

} // namespace i18n
