.pragma library
// Where the sun is, for the maps that draw day and night (Clock's TerminatorMap, the WorldMap part) and the
// sentences that count who is in the dark. Worked out from the clock alone; nothing is fetched.

// Where the sun stands straight overhead at a moment (seconds since 1970, UTC), in degrees: { lat, lon }.
// The declination is the year's cosine, good to about a degree; the longitude follows the clock, moved by the
// equation of time (the sun runs up to 16 minutes early or late through the year), in its usual three-term
// form. https://gml.noaa.gov/grad/solcalc/solareqns.PDF has the fuller series these shorten.
function subsolarPoint(epochSec) {
    var d = new Date(epochSec * 1000);
    var day = (d.getTime() - Date.UTC(d.getUTCFullYear(), 0, 0)) / 86400000;
    var decl = -23.44 * Math.cos((2 * Math.PI / 365) * (day + 10));
    var b = (2 * Math.PI / 364) * (day - 81);
    var early = 9.87 * Math.sin(2 * b) - 7.53 * Math.cos(b) - 1.5 * Math.sin(b);   // minutes
    var hours = d.getUTCHours() + d.getUTCMinutes() / 60 + d.getUTCSeconds() / 3600 + early / 60;
    var lon = (12 - hours) * 15;
    while (lon > 180) lon -= 360;
    while (lon < -180) lon += 360;
    return { lat: decl, lon: lon };
}

// The sine of the sun's height above the horizon at a place, for a subsolar point: above 0 is day, 0 to
// -0.1 civil twilight (6 degrees under), and under -0.21 (12 degrees) the sky is dark.
function sunHeight(lat, lon, sub) {
    var r = Math.PI / 180;
    return Math.sin(lat * r) * Math.sin(sub.lat * r) + Math.cos(lat * r) * Math.cos(sub.lat * r) * Math.cos((lon - sub.lon) * r);
}
