# Changelog

## v1.0 — 2026-12-29

- Versão inicial do MicShare (concurrent mic).
- Payload `mic-share` do COPG v7.5.1, sem modificações (Apache-2.0).
- `service.sh`: injeção pós-boot no `audioserver` via `mapinject`, watchdog de 5 s,
  re-injeção por PID e crash-guard (3 reinícios rápidos do `audioserver` param a injeção).
- Toggle ao vivo em `/data/system/micshare` (`1` liga, `0` desliga), espelhado em
  `/data/system/copg_micshare`.
- `customize.sh` seleciona o payload por ABI (arm64-v8a / armeabi-v7a).
- `sepolicy.rule` com as regras `execmem`/`execmod` do hook.
