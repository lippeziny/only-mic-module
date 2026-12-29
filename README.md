# MicShare (concurrent mic)

Módulo para Magisk, KernelSU e APatch que permite dois apps captarem o microfone ao mesmo tempo no Android 10+ — por exemplo, o chat de voz de um jogo e um gravador de tela.

| | |
|---|---|
| **Versão** | v1.0 |
| **Autor** | ANON |
| **Payload** | derivado do COPG (Apache-2.0) |
| **ABIs** | arm64-v8a, armeabi-v7a |
| **Requer** | Android 10+ (API 29), root (KernelSU / Magisk / APatch) |
| **Não requer** | Zygisk, LSPosed, Xposed |

## O problema

A partir do Android 10 (API 29), o Android restringe a captura concorrente do microfone: enquanto um app está gravando, o segundo app que tenta capturar recebe silêncio. O sistema refaz o estado de silenciamento das entradas de áudio a cada mudança de captura.

O MicShare injeta no processo `audioserver` o `libmicshare.so`, que aplica um hook inline em `AudioPolicyService::updateUidStates_l` e pula a recomputação que silencia a segunda captura enquanto o toggle está ligado. Os dois apps passam a receber o mesmo microfone.

## Como funciona

```
service.sh (pós-boot)
   │  espera sys.boot_completed + 5 s
   │
   ├─ espelha /data/system/micshare → /data/system/copg_micshare (lido pela lib ao vivo)
   │
   └─ loop a cada 5 s
        ├─ pidof audioserver
        ├─ PID novo?  → mapinject <pid> payload/libmicshare.so
        │                 └─ injeção por ptrace/mmap no próprio processo
        └─ crash-guard: 3 restarts do audioserver em <15 s após injeção → para de injetar
```

1. `service.sh` roda depois do boot e mantém um loop de 5 s.
2. A cada PID novo do `audioserver`, chama `payload/mapinject <pid> payload/libmicshare.so` (injeção por `ptrace`/`process_vm_writev`, sem `dlopen` e sem alterar `/system`).
3. A `libmicshare.so` resolve `updateUidStates_l` nas bibliotecas de audio policy (por xref), instala o hook inline e lê o arquivo de estado a cada chamada:
   - `1` → o recálculo de silenciamento é pulado;
   - `0` → passthrough, comportamento normal do Android.
4. O toggle aplica ao vivo, sem reboot: o loop reescreve o espelho em até 5 s.

### Componentes

| arquivo | papel |
|---|---|
| `module.prop` | metadados do módulo |
| `customize.sh` | instalador: valida Android 10+, escolhe o payload pela ABI e remove as variantes não usadas |
| `service.sh` | watchdog: espera o boot, espelha o toggle e injeta no `audioserver` |
| `sepolicy.rule` | regras `execmem`/`execmod` de que o hook inline precisa |
| `payload/mapinject` | injetor (`mapinject <pid> <so>`) |
| `payload/libmicshare.so` | payload do hook |
| `META-INF/` | template de instalação (Magisk/KernelSU) |

### Payload

Os quatro binários de `payload/` foram copiados sem modificações do COPG v7.5.1 (pasta `micshare/` do release), licença Apache-2.0. Checksums em [`NOTICE`](NOTICE).

## Instalação

1. Baixe o `MicShare-v1.0.zip` na aba **Releases**.
2. Instale pelo gerenciador de root:
   - **KernelSU**: Módulos → `+` → selecione o zip.
   - **Magisk**: Módulos → Instalar a partir do armazenamento.
   - **APatch**: mesma tela de módulos.
3. **Reinicie o aparelho por completo** (reboot normal).

> **Use reboot completo, não "soft restart".** O soft reboot do KernelSU combinado com módulos Zygisk/Xposed (ex.: Vector) pode deixar `vectord`/`system_server` inconsistentes e derrubar SystemUI/system_server (bugs conhecidos: `JingMatrix/Vector#1130`, `KernelSU-Next#1778`).

## Verificação

```sh
su -c 'pidof audioserver'
su -c 'cat /data/system/micshare'          # 1 = ligado
su -c 'logcat -d | grep -i mic-share'      # "mic-share installed: updateUidStates_l @ ... (enabled=1)"
```

O hook é instalado no processo `audioserver`; a mensagem aparece no logcat com a tag `MICSHARE`.

## Uso e toggle

- **Ativo por padrão** na primeira instalação.
- Desligar (efeito em até 5 s, sem reboot):
  ```sh
  su -c 'echo 0 > /data/system/micshare'
  ```
- Ligar de novo:
  ```sh
  su -c 'echo 1 > /data/system/micshare'
  ```

O valor é espelhado pelo `service.sh` em `/data/system/copg_micshare`, que é o caminho compilado dentro da lib. Não escreva direto no `copg_micshare`: use `/data/system/micshare`.

Se o crash-guard tiver disparado (3 restarts rápidos do `audioserver`), a injeção fica parada até o próximo boot.

## Limitações e segurança

- É um hook inline em código nativo do `audioserver`; se a ROM mudar `updateUidStates_l`, usar bibliotecas divididas (há relato de crash do `audioserver` em OnePlus) ou mudar o layout do `libaudiopolicycomponents`, o hook pode falhar ou derrubar o `audioserver`. O crash-guard para após 3 restarts para o áudio se recuperar sozinho.
- Não há garantia de funcionamento em todas as ROMs/versões; o payload foi feito para Android 10+ e o teste de runtime depende do aparelho.
- Não é necessário Zygisk nem Xposed; a injeção depende apenas de root.
- O toggle é um arquivo comum em `/data/system` (permissão 0644).

## Desinstalação

1. Remova o módulo pelo gerenciador de root.
2. Reinicie.
3. Opcional: `su -c 'rm -f /data/system/micshare /data/system/copg_micshare'`.

## Estrutura do repositório

```
module.prop            metadados do módulo
customize.sh           instalador
service.sh             watchdog pós-boot + injeção
sepolicy.rule          política SELinux do hook
payload/               binários do payload (COPG v7.5.1, Apache-2.0)
META-INF/              template de instalação
README.md              este arquivo
CHANGELOG.md           histórico de versões
NOTICE                 origem e checksums do payload
LICENSE                Apache License 2.0
```

## Build do zip

A partir da raiz do repositório:

```sh
zip -r9 MicShare-v1.0.zip module.prop customize.sh service.sh sepolicy.rule payload META-INF LICENSE NOTICE
```

O instalador escolhe `libmicshare_${ABI}.so` / `mapinject_${ABI}` em tempo de instalação; o zip carrega as duas ABIs.

## Créditos e licença

- **Payload `mic-share`**: [COPG](https://github.com/AlirezaParsi/COPG) v7.5.1, de AlirezaParsi e contribuidores — Apache-2.0.
- **Módulo e documentação**: ANON / `lippeziny/only-mic-module` — Apache-2.0.

Este projeto é independente do COPG e não é afiliado ao autor original. Licença completa em [`LICENSE`](LICENSE).
