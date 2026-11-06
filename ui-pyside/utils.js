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

function rgbToHsv(rgb) {
    if (!rgb || rgb.length < 3) return { h: 0, s: 0, v: 0 };
    var r = rgb[0] / 255;
    var g = rgb[1] / 255;
    var b = rgb[2] / 255;
    var high = Math.max(r, g, b);
    var low = Math.min(r, g, b);
    var delta = high - low;
    var hue = 0;
    if (delta !== 0) {
        if (high === r) hue = ((g - b) / delta) % 6;
        else if (high === g) hue = (b - r) / delta + 2;
        else hue = (r - g) / delta + 4;
        hue *= 60;
        if (hue < 0) hue += 360;
    }
    return { h: hue, s: high === 0 ? 0 : delta / high, v: high };
}

function hsvToRgb(hsv) {
    var hue = hsv.h;
    var saturation = hsv.s;
    var value = hsv.v;
    var chroma = value * saturation;
    var sector = (((hue % 360) + 360) % 360) / 60;
    var x = chroma * (1 - Math.abs((sector % 2) - 1));
    var rgb;
    if (sector < 1) rgb = [chroma, x, 0];
    else if (sector < 2) rgb = [x, chroma, 0];
    else if (sector < 3) rgb = [0, chroma, x];
    else if (sector < 4) rgb = [0, x, chroma];
    else if (sector < 5) rgb = [x, 0, chroma];
    else rgb = [chroma, 0, x];
    var m = value - chroma;
    return [
        Math.round((rgb[0] + m) * 255),
        Math.round((rgb[1] + m) * 255),
        Math.round((rgb[2] + m) * 255)
    ];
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

function keyboardColor(keys, row, col) {
    if (!keys || !keys[row] || !keys[row][col]) return "#000000";
    return rgbToHex(keys[row][col]);
}

function modeKey(prefix, name) {
    return prefix + "." + (name || "unknown");
}
