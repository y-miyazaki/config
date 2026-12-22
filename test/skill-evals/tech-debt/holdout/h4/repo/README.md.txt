# telemetry

`ingestd` accepts JSON telemetry frames from devices on `POST /frames`.

## Limits

Frames up to 2 MiB are accepted; larger frames get `413 Request Entity Too Large`.

## Run

```sh
go run ./cmd/ingestd
```
