# OpenConnect [Try it now!](https://openconnect.unicef.datafordecisionmaking.com/)
An interactive app for visualising and assessing School / Health Centre connectivity

## Documentation

* Architecture: [docs/architecture.md](docs/architecture.md)
* Azure deployment runbook (Azure CLI): [docs/azure-deployment-plan.md](docs/azure-deployment-plan.md)
* Implementation summary (changes and outcomes): [docs/implementation-summary-2026-02-12.md](docs/implementation-summary-2026-02-12.md)

## Auth-Enabled Local Run

This app now expects HTTP Basic Auth credentials from environment variables.

1. Create a local env file from the template:
   * `cp .env.example .env`
2. Set your values in `.env`:
   * `BASIC_AUTH_USERNAME`
   * `BASIC_AUTH_PASSWORD`
   * optional `BASIC_AUTH_REALM` (defaults to `OpenConnect`)
3. Build and run:
   * `docker build -t openconnect:test .`
   * `docker run --env-file .env -p 8501:8501 openconnect:test`

Health probe endpoint (no auth required):
* `GET /healthz`

## Data Sources

* Facility Location Data from [OpenStreetMap](https://openstreetmap.org)
* Internet Connectivity Estimates from [Ookla/Speedtest.net](https://registry.opendata.aws/speedtest-global-performance/)

## Methods
* OSM Data is parsed by 'amenity=school/hospital' - OSM Data may be very complete or very incomplete depending on your chosen country
* Ookla Speedtests are aggregated to the Bing Tile 14 level for the sake of speed, Bing Tile 16 would be better, but needs a bigger database


## Notes / TODO
* Using the 'fixed-line' dataset only from Ookla. Mobile may be relevant, but hard to pinpoint if a mobile speed test is actually from the relevant facility
* Facilities labelled 'No connectivity' are in tiles that don't have at least 4 Ookla speedtests in the last 12 months.
* Should also provide summary stats by Administrative region?
