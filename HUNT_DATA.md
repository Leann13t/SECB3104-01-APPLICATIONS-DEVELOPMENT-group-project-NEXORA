# Offline Hunt country boundaries

The country menu uses local point-in-polygon tests. The borders are approximate and only affect the initial country filter.

- Malaysia © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [geoBoundaries gbOpen MYS ADM0](https://www.geoboundaries.org/data/snapshots/1c423398df24ddf6e730b116567d2181c9782778d0459c3f3b76ca2f9f12b6bc/gbOpen/MYS/ADM0/geoBoundaries-MYS-ADM0_simplified.geojson). The Malaysia data is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The bundled JSON includes the simplified rings and adds bounding boxes for lookup.
- The other eight countries use public-domain [Natural Earth 1:10m Admin 0](https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-countries/), simplified to 0.002 degrees.

In assets/hunt_countries.json each country maps to a list of polygons. Each polygon contains a west, south, east, north bounding box and then the original ring structure with longitude first. The first ring is the exterior and the remaining rings are holes.
