# Security policy

## Scope

This project is a local macOS watchdog for the native-messaging integration
used by the Codex/ChatGPT Chrome workflow. It is not an official OpenAI
component and does not collect or transmit telemetry.

## Reporting a vulnerability

Do not publish secrets, browser profiles, cookies, screenshots, native-host
manifests, or log files in a public issue. Report a suspected vulnerability to
the repository owner privately through GitHub or open a minimal issue that
contains only reproduction steps and sanitized output.

Before sharing diagnostics, remove:

- home-directory paths and usernames;
- access tokens, client secrets, cookies, and session identifiers;
- campaign, account, or customer data;
- complete contents of Chrome profiles or native-host manifests.

## Safety guarantees

The watchdog is designed to avoid force-quitting Chrome, deleting profiles,
touching cookies, or modifying pages and campaigns. It limits automatic native
host repairs to three attempts per rolling hour and uses private local logs.
