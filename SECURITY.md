# Security

Use only devices and apps you are authorized to manage. Do not disable normal device trust, account restrictions or authentication. Do not enter Apple credentials in an issue or shell argument. Authentication is delegated to the upstream signer.

Keep IPA files, provisioning profiles, private keys, pairing records, device IDs, account files, logs and screenshots outside the repository. They may contain sensitive material. Runtime USB sockets are local only. Verify upstream downloads and review code before running it.

Report security issues privately; redact any identifying data. Public issue reporting should contain only sanitized diagnostics.