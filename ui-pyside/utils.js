.pragma library

function clamp(value, low, high) {
    return Math.min(high, Math.max(low, value));
}

function hexToRgb(hex) {
    if (typeof hex !== "string") return null;
    var match = /^#?([0-9a-fA-F]{6})$/.exec(hex.trim());
    if (!match) return null;
    var number = parseInt(match[1], 16);
    return [(number >> 16) & 255, (number >> 8) & 255, number & 255];
}

function rgbToHex(rgb) {
    if (!rgb || rgb.length < 3) return "#000000";
    function part(value) {
        var text = Math.round(clamp(Number(value), 0, 255)).toString(16);
        return text.length < 2 ? "0" + text : text;
    }
    return "#" + part(rgb[0]) + part(rgb[1]) + part(rgb[2]);
}

function samePoints(a, b) {
    if (!a || !b || a.length !== b.length) return false;
    for (var i = 0; i < a.length; i += 1) {
        if (a[i][0] !== b[i][0] || a[i][1] !== b[i][1]) return false;
    }
    return true;
}

function copyPoints(points) {
    var result = [];
    if (!points) return result;
    for (var i = 0; i < points.length; i += 1) {
        result.push([points[i][0], points[i][1]]);
    }
    return result;
}

function dutyAtTemp(temp, points) {
    if (!points || points.length === 0) return 0;
    if (temp <= points[0][0]) return points[0][1];
    for (var i = 0; i < points.length - 1; i += 1) {
        var a = points[i];
        var b = points[i + 1];
        if (temp >= a[0] && temp <= b[0]) {
            if (b[0] === a[0]) return a[1];
            var ratio = (temp - a[0]) / (b[0] - a[0]);
            return Math.round(a[1] + ratio * (b[1] - a[1]));
        }
    }
    return points[points.length - 1][1];
}

function movePoint(points, index, temp, duty) {
    var next = copyPoints(points);
    if (index < 0 || index >= next.length) return next;
    var low = index === 0 ? 0 : points[index - 1][0] + 2;
    var high = index === points.length - 1 ? 100 : points[index + 1][0] - 2;
    next[index][0] = Math.round(clamp(temp, low, high));
    next[index][1] = Math.round(clamp(duty, 0, 100));
    return next;
}

function tempRangeOf(series) {
    var temps = [];
    for (var i = 0; i < series.length; i += 1) {
        for (var j = 0; j < series[i].length; j += 1) temps.push(series[i][j][0]);
    }
    if (temps.length === 0) return { lo: 0, hi: 100 };
    var lo = Math.min.apply(null, temps);
    var hi = Math.max.apply(null, temps);
    return { lo: lo, hi: Math.max(lo + 1, hi) };
}

function formatInt(value) {
    var number = Math.round(Number(value) || 0);
    return String(number).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
}
