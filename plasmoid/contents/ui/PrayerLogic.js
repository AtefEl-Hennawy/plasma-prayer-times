// SPDX-License-Identifier: MIT
// Source contract: Archive.tar.gz / workers/prayer_fetch.py and
// widgets/Hijri_Date.lua. No network operations or Qt dependencies here.
.pragma library

var NAMES = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"];
// Midnight is an informational night marker, not one of the five prayers.
var DISPLAY_NAMES = ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha", "Midnight"];
var REQUIRED = ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha", "Midnight", "Lastthird"];
var HIJRI_EN = ["Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani",
                "Jumada al-Ula", "Jumada al-Akhirah", "Rajab", "Sha'ban",
                "Ramadan", "Shawwal", "Dhu al-Qi'dah", "Dhu al-Hijjah"];
var HIJRI_AR = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى",
                "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"];

function pad(number) { return (number < 10 ? "0" : "") + number; }
function iso(date) {
    return date.getFullYear() + "-" + pad(date.getMonth() + 1) + "-" + pad(date.getDate());
}
function offsetDate(date, offset) {
    // Noon avoids DST midnight discontinuities when shifting civil dates.
    return new Date(date.getFullYear(), date.getMonth(), date.getDate() + offset, 12, 0, 0, 0);
}
function fromISO(value) {
    var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value || "");
    if (!m) return null;
    var d = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 12, 0, 0, 0);
    return iso(d) === value ? d : null;
}
function parseTime(input) {
    // AlAdhan may return timezone annotations such as "05:04 (EET)".
    var m = /^\s*(\d{1,2}):(\d{2})(?:\s|$)/.exec(input || "");
    if (!m || Number(m[1]) > 23 || Number(m[2]) > 59) return null;
    return pad(Number(m[1])) + ":" + m[2];
}
function timestamp(day, time) {
    var d = fromISO(day);
    var value = parseTime(time);
    if (!d || !value) return NaN;
    return new Date(d.getFullYear(), d.getMonth(), d.getDate(),
                    Number(value.substr(0, 2)), Number(value.substr(3, 2)), 0, 0).getTime();
}
function urlFor(date, cfg) {
    if (!fromISO(date)) throw new Error("Invalid date");
    var params = ["midnightMode=" + encodeURIComponent(String(cfg.midnightMode === 0 ? 0 : 1)),
                  "school=" + encodeURIComponent(String(cfg.school || 0))];
    var method = String(cfg.method || "auto");
    if (method !== "auto") {
        if (!/^\d+$/.test(method)) throw new Error("Invalid method");
        params.push("method=" + encodeURIComponent(method));
    }
    var endpoint;
    if (cfg.mode === "city") {
        if (!cfg.city || !cfg.country) throw new Error("City and country are required");
        endpoint = "timingsByCity";
        params.push("city=" + encodeURIComponent(cfg.city));
        params.push("country=" + encodeURIComponent(cfg.country));
        if (cfg.state) params.push("state=" + encodeURIComponent(cfg.state));
    } else if (cfg.mode === "coordinates") {
        var lat = Number(cfg.latitude), lon = Number(cfg.longitude);
        if (!isFinite(lat) || !isFinite(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180)
            throw new Error("Invalid latitude or longitude");
        endpoint = "timings";
        params.push("latitude=" + encodeURIComponent(String(lat)));
        params.push("longitude=" + encodeURIComponent(String(lon)));
    } else {
        throw new Error("Invalid location mode");
    }
    var d = fromISO(date);
    var apiDate = pad(d.getDate()) + "-" + pad(d.getMonth() + 1) + "-" + d.getFullYear();
    return "https://api.aladhan.com/v1/" + endpoint + "/" + apiDate + "?" + params.join("&");
}
function normalize(response) {
    if (!response || Number(response.code) !== 200 || !response.data || !response.data.timings)
        throw new Error("Unsuccessful AlAdhan response");
    var source = response.data;
    var timings = {};
    for (var i = 0; i < REQUIRED.length; ++i) {
        var name = REQUIRED[i];
        timings[name] = parseTime(source.timings[name]);
        if (timings[name] === null) throw new Error("Missing/invalid prayer time: " + name);
    }
    var h = source.date && source.date.hijri;
    if (!h || !h.month) throw new Error("Missing Hijri date");
    var day = Number(h.day), month = Number(h.month.number), year = Number(h.year);
    if (!Number.isInteger(day) || day < 1 || day > 30 ||
        !Number.isInteger(month) || month < 1 || month > 12 ||
        !Number.isInteger(year) || year < 1) throw new Error("Invalid Hijri date");
    return {times: timings, hijri: {day: day, month: month, year: year}};
}
function nightTimestamp(day, times, name) {
    // AlAdhan associates the midnight marker with the preceding evening.
    // A clock value before Maghrib belongs to the following civil day.
    var result = timestamp(day, times[name]);
    var maghrib = timestamp(day, times.Maghrib);
    if (isFinite(result) && isFinite(maghrib) && result < maghrib)
        return timestamp(iso(offsetDate(fromISO(day), 1)), times[name]);
    return result;
}
function eventsAround(cache, today) {
    var out = [];
    for (var shift = -1; shift <= 1; ++shift) {
        var day = iso(offsetDate(today, shift));
        if (!cache[day]) continue;
        for (var i = 0; i < NAMES.length; ++i) {
            var name = NAMES[i];
            var ts = timestamp(day, cache[day].times[name]);
            if (isFinite(ts)) out.push({name: name, ts: ts, day: day});
        }
    }
    out.sort(function(a, b) { return a.ts - b.ts; });
    return out;
}
// The compact panel follows the Conky companion-event windows. Sunrise is
// relevant only after Fajr and before sunrise; Islamic midnight only after
// Isha and before the calculated midnight for that night. These are NOT
// included in eventsAround(), which remains the five-prayer schedule used
// by the expanded popup and its next-prayer highlighting.
function compactExtra(cache, nowDate) {
    var nowMs = nowDate.getTime();
    var best = null;
    for (var shift = -1; shift <= 1; ++shift) {
        var day = iso(offsetDate(nowDate, shift));
        var data = cache[day];
        if (!data) continue;
        var times = data.times;
        var fajr = timestamp(day, times.Fajr);
        var sunrise = timestamp(day, times.Sunrise);
        if (isFinite(fajr) && isFinite(sunrise) && fajr <= nowMs && nowMs < sunrise &&
            (!best || sunrise < best.ts))
            best = {name: "Sunrise", ts: sunrise, day: day};
        var isha = timestamp(day, times.Isha);
        var midnight = nightTimestamp(day, times, "Midnight");
        if (isFinite(isha) && isFinite(midnight) && isha <= nowMs && nowMs < midnight &&
            (!best || midnight < best.ts))
            best = {name: "Midnight", ts: midnight, day: day};
    }
    return best;
}
// Keep extra events entirely in the pill/hover. Everywhere else the
// next prayer is selected solely from the five canonical prayers.
function compactState(cache, nowDate, beforeMinutes, afterMinutes) {
    var nowMs = nowDate.getTime();
    var prayerState = stateFor(eventsAround(cache, nowDate), nowMs,
                               beforeMinutes, afterMinutes);
    var extra = compactExtra(cache, nowDate);
    if (!extra || (prayerState.next && extra.ts >= prayerState.next.ts))
        return prayerState;
    var remaining = Math.ceil((extra.ts - nowMs) / 60000);
    if (extra.ts - nowMs <= Math.max(0, beforeMinutes) * 60000)
        return {mode: "countdown", event: extra, next: extra,
                previous: prayerState.previous, displayName: extra.name,
                short: "−" + remaining + "m", detail: "In " + remaining + " min"};
    return {mode: "scheduled", event: extra, next: extra,
            previous: prayerState.previous, displayName: extra.name,
            short: "", detail: "Upcoming event"};
}
function label(name, ts) {
    return name === "Dhuhr" && (new Date(ts)).getDay() === 5 ? "Jumu'ah" : name;
}
function stateFor(events, nowMs, beforeMinutes, afterMinutes) {
    var previous = null, next = null;
    for (var i = 0; i < events.length; ++i) {
        if (events[i].ts <= nowMs) previous = events[i];
        else { next = events[i]; break; }
    }
    var beforeMs = Math.max(0, beforeMinutes) * 60000;
    var afterMs = Math.max(0, afterMinutes) * 60000;
    // Always prioritize the next prayer when it is inside its lead window.
    if (next && next.ts - nowMs <= beforeMs) {
        var remaining = Math.ceil((next.ts - nowMs) / 60000);
        return {mode: "countdown", event: next, next: next, previous: previous,
                displayName: label(next.name, next.ts), short: "−" + remaining + "m",
                detail: "In " + remaining + " min"};
    }
    if (previous && afterMs > 0 && nowMs - previous.ts <= afterMs) {
        var elapsed = Math.floor((nowMs - previous.ts) / 60000);
        return {mode: "elapsed", event: previous, next: next, previous: previous,
                displayName: label(previous.name, previous.ts),
                short: elapsed === 0 ? "Now" : "+" + elapsed + "m",
                detail: elapsed === 0 ? "Prayer time now" : elapsed + " min since prayer"};
    }
    if (next) {
        return {mode: "scheduled", event: next, next: next, previous: previous,
                displayName: label(next.name, next.ts), short: "", detail: "Upcoming prayer"};
    }
    return {mode: "loading", event: null, next: null, previous: previous,
            displayName: "Prayers", short: "—", detail: "Loading the next prayer"};
}
// Compact, whole-minute durations for the hero line and the panel hover.
// Round future events up (so it never says 0 while still approaching), and
// elapsed time down (so it never claims a minute has passed too early).
function durationText(minutes) {
    var m = Math.max(0, Math.floor(minutes));
    if (m < 60) return m + " min";
    return Math.floor(m / 60) + "h " + pad(m % 60) + "m";
}
function countdownText(next, nowMs) {
    return next ? "In " + durationText(Math.ceil((next.ts - nowMs) / 60000))
                : "Loading next prayer";
}
function elapsedText(previous, nowMs) {
    return previous ? durationText(Math.floor((nowMs - previous.ts) / 60000))
                      + " since " + label(previous.name, previous.ts) : "";
}
function formatTime(ts, use24h) {
    if (!isFinite(ts)) return "—";
    var date = new Date(ts);
    var h = date.getHours(), min = pad(date.getMinutes());
    if (use24h) return pad(h) + ":" + min;
    return (h % 12 || 12) + ":" + min + (h < 12 ? " AM" : " PM");
}
function hijriText(h, arabic) {
    if (!h || !h.month) return "Hijri date unavailable";
    var months = arabic ? HIJRI_AR : HIJRI_EN;
    return arabic ? h.day + " " + months[h.month - 1] + " " + h.year + " هـ"
                  : h.day + " " + months[h.month - 1] + " " + h.year + " AH";
}
function view(cache, nowDate, hijriOffset, beforeMinutes, afterMinutes) {
    var today = iso(nowDate);
    var todayData = cache[today];
    var events = eventsAround(cache, nowDate);
    var state = stateFor(events, nowDate.getTime(), beforeMinutes, afterMinutes);
    // Source Hijri widget starts a new Hijri day at local Maghrib.
    var maghribTs = todayData ? timestamp(today, todayData.times.Maghrib) : NaN;
    var rollover = isFinite(maghribTs) && nowDate.getTime() >= maghribTs;
    var hijriKey = iso(offsetDate(nowDate, hijriOffset + (rollover ? 1 : 0)));
    var hijri = cache[hijriKey] ? cache[hijriKey].hijri : null;
    // Conky's main prayer row advances Dhuhr to the new Islamic day at
    // Maghrib, including the Friday Jumu'ah label and Friday's own time.
    // Other non-active rows retain today's timings. Most importantly, the
    // highlighted NEXT prayer uses the exact same event timestamp as the
    // hero/countdown/hover, even if that event belongs to tomorrow.
    var highlightName = state.next ? state.next.name : null;
    var dhuhrDay = rollover ? iso(offsetDate(nowDate, 1)) : today;
    var rows = [];
    if (todayData) for (var i = 0; i < DISPLAY_NAMES.length; ++i) {
        var name = DISPLAY_NAMES[i];
        var day = name === "Dhuhr" ? dhuhrDay : today;
        var dayData = cache[day];
        var ts = dayData ? (name === "Midnight" ? nightTimestamp(day, dayData.times, name)
                                                  : timestamp(day, dayData.times[name])) : NaN;
        var active = !!highlightName && highlightName === name;
        if (active) ts = state.next.ts; // One timestamp, in every view.
        // When tomorrow's Dhuhr hasn't been fetched, keep its day-correct
        // Friday label, but never display yesterday's clock time as a fallback.
        var labelTs = isFinite(ts) ? ts : timestamp(day, "12:00");
        rows.push({name: label(name, labelTs), key: name, ts: ts,
                   active: active});
    }
    return {today: today, ready: !!todayData, state: state, rows: rows,
            hijri: hijri, rollover: rollover, hijriKey: hijriKey};
}
