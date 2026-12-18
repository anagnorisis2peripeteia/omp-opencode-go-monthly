# OpenCode Go monthly guard for omp

Tested with omp **19.8.2**. [Daily compatibility checks](https://github.com/anagnorisis2peripeteia/omp-opencode-go-monthly/actions/workflows/compat.yml)

From the parent directory of your local copy:

```sh
omp install ./omp-opencode-go-monthly
omp usage --provider opencode-go --redact
```

Start a new session. The extension stops paid Go requests when the active account reports an exhausted monthly allowance, even if billing could roll over to balance. Free models and the existing 5-hour and weekly checks are unchanged. The report can lag usage. Missing, expired or ambiguous reports do not stop a request.

## Optional Tern companion

```sh
tern plugin install github.com/anagnorisis2peripeteia/omp-opencode-go-monthly/tern
```

In **Edit widgets**, keep the built-in **OpenCode Go** meter. Remove the old separate Monthly widget if present. The companion adds `Mo` inside the native meter. The fill is usage; the tick marks the share of time elapsed. Monthly pace uses the previous reset from local omp history, or a dimmer estimate based on the previous calendar anniversary when history is unavailable. The companion never registers a second widget.

## Native alternative

[Native branch](https://github.com/anagnorisis2peripeteia/oh-my-pi/tree/feat/opencode-go-monthly) · [Release patches](https://github.com/anagnorisis2peripeteia/omp-opencode-go-monthly/releases). Use the native branch **instead of** the extension for quota-aware routing. The Tern companion works with either.
