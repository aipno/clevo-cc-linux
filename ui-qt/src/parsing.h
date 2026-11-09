#pragma once

#include <QJsonValue>
#include <QVariantMap>

#include <optional>

namespace parsing {

std::optional<QVariantMap> parseCurve(const QJsonValue &raw);
QVariantMap parseKeyboard(const QJsonValue &raw);
QVariantMap parsePower(const QJsonValue &raw);
QVariantMap emptyUsage();

} // namespace parsing
