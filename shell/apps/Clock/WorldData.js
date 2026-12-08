.pragma library
// The cities the Clock offers by name. Where the sun is lives in Look/Sun.js and the land in Look/Land.js,
// which the other windows' maps share.

// Curated global cities with coordinates for instant offline search and map pins.
var CITIES = [
    { city: "Brisbane",      zone: "Australia/Brisbane",   lat: -27.47, lon:  153.03 },
    { city: "Sydney",        zone: "Australia/Sydney",     lat: -33.87, lon:  151.21 },
    { city: "Melbourne",     zone: "Australia/Melbourne",  lat: -37.81, lon:  144.96 },
    { city: "Perth",         zone: "Australia/Perth",      lat: -31.95, lon:  115.86 },
    { city: "Auckland",      zone: "Pacific/Auckland",     lat: -36.85, lon:  174.76 },
    { city: "Tokyo",         zone: "Asia/Tokyo",           lat:  35.68, lon:  139.69 },
    { city: "Seoul",         zone: "Asia/Seoul",           lat:  37.57, lon:  126.98 },
    { city: "Singapore",     zone: "Asia/Singapore",       lat:   1.35, lon:  103.82 },
    { city: "Hong Kong",     zone: "Asia/Hong_Kong",       lat:  22.32, lon:  114.17 },
    { city: "Taipei",        zone: "Asia/Taipei",          lat:  25.03, lon:  121.57 },
    { city: "Shanghai",      zone: "Asia/Shanghai",        lat:  31.23, lon:  121.47 },
    { city: "Bangkok",       zone: "Asia/Bangkok",         lat:  13.76, lon:  100.50 },
    { city: "Jakarta",       zone: "Asia/Jakarta",         lat:  -6.21, lon:  106.85 },
    { city: "Mumbai",        zone: "Asia/Kolkata",         lat:  19.08, lon:   72.88 },
    { city: "Bengaluru",     zone: "Asia/Kolkata",         lat:  12.97, lon:   77.59 },
    { city: "Dubai",         zone: "Asia/Dubai",           lat:  25.20, lon:   55.27 },
    { city: "Riyadh",        zone: "Asia/Riyadh",          lat:  24.71, lon:   46.68 },
    { city: "Istanbul",      zone: "Europe/Istanbul",      lat:  41.01, lon:   28.98 },
    { city: "Cairo",         zone: "Africa/Cairo",         lat:  30.04, lon:   31.24 },
    { city: "Nairobi",       zone: "Africa/Nairobi",       lat:  -1.29, lon:   36.82 },
    { city: "Johannesburg",  zone: "Africa/Johannesburg",  lat: -26.20, lon:   28.05 },
    { city: "Lagos",         zone: "Africa/Lagos",         lat:   6.52, lon:    3.38 },
    { city: "Athens",        zone: "Europe/Athens",        lat:  37.98, lon:   23.73 },
    { city: "Berlin",        zone: "Europe/Berlin",        lat:  52.52, lon:   13.41 },
    { city: "Zurich",        zone: "Europe/Zurich",        lat:  47.37, lon:    8.54 },
    { city: "Paris",         zone: "Europe/Paris",         lat:  48.86, lon:    2.35 },
    { city: "Amsterdam",     zone: "Europe/Amsterdam",     lat:  52.37, lon:    4.90 },
    { city: "Stockholm",     zone: "Europe/Stockholm",     lat:  59.33, lon:   18.07 },
    { city: "Madrid",        zone: "Europe/Madrid",        lat:  40.42, lon:   -3.70 },
    { city: "Rome",          zone: "Europe/Rome",          lat:  41.90, lon:   12.50 },
    { city: "London",        zone: "Europe/London",        lat:  51.51, lon:   -0.13 },
    { city: "Dublin",        zone: "Europe/Dublin",        lat:  53.35, lon:   -6.26 },
    { city: "Lisbon",        zone: "Europe/Lisbon",        lat:  38.72, lon:   -9.14 },
    { city: "Reykjavik",     zone: "Atlantic/Reykjavik",   lat:  64.15, lon:  -21.94 },
    { city: "São Paulo",     zone: "America/Sao_Paulo",    lat: -23.55, lon:  -46.63 },
    { city: "Buenos Aires",  zone: "America/Argentina/Buenos_Aires", lat: -34.60, lon: -58.38 },
    { city: "Santiago",      zone: "America/Santiago",     lat: -33.45, lon:  -70.67 },
    { city: "Bogotá",        zone: "America/Bogota",       lat:   4.71, lon:  -74.07 },
    { city: "New York",      zone: "America/New_York",     lat:  40.71, lon:  -74.01 },
    { city: "Toronto",       zone: "America/Toronto",      lat:  43.65, lon:  -79.38 },
    { city: "Miami",         zone: "America/New_York",     lat:  25.76, lon:  -80.19 },
    { city: "Chicago",       zone: "America/Chicago",      lat:  41.88, lon:  -87.63 },
    { city: "Austin",        zone: "America/Chicago",      lat:  30.27, lon:  -97.74 },
    { city: "Mexico City",   zone: "America/Mexico_City",  lat:  19.43, lon:  -99.13 },
    { city: "Denver",        zone: "America/Denver",       lat:  39.74, lon: -104.99 },
    { city: "Los Angeles",   zone: "America/Los_Angeles",  lat:  34.05, lon: -118.24 },
    { city: "San Francisco", zone: "America/Los_Angeles",  lat:  37.77, lon: -122.42 },
    { city: "Seattle",       zone: "America/Los_Angeles",  lat:  47.61, lon: -122.33 },
    { city: "Vancouver",     zone: "America/Vancouver",    lat:  49.28, lon: -123.12 },
    { city: "Honolulu",      zone: "Pacific/Honolulu",     lat:  21.31, lon: -157.86 }
];

function findCoords(cityName, zoneName) {
    var cn = String(cityName || "").toLowerCase();
    var zn = String(zoneName || "").toLowerCase();
    for (var i = 0; i < CITIES.length; i++) {
        if (CITIES[i].city.toLowerCase() === cn) return { lat: CITIES[i].lat, lon: CITIES[i].lon };
    }
    for (var j = 0; j < CITIES.length; j++) {
        if (CITIES[j].zone.toLowerCase() === zn) return { lat: CITIES[j].lat, lon: CITIES[j].lon };
    }
    return null;
}

function searchCities(query, existingCities) {
    var q = String(query || "").trim().toLowerCase();
    var have = {};
    for (var i = 0; i < existingCities.length; i++) {
        have[String(existingCities[i].city || "").toLowerCase()] = true;
    }
    var out = [];
    for (var j = 0; j < CITIES.length; j++) {
        var c = CITIES[j];
        if (have[c.city.toLowerCase()]) continue;
        if (!q || c.city.toLowerCase().indexOf(q) >= 0 || c.zone.toLowerCase().indexOf(q) >= 0) {
            out.push(c);
            if (out.length >= 8) break;
        }
    }
    return out;
}

