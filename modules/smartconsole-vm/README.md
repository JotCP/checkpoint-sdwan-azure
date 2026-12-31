# module: smartconsole-vm

Windows Server 2022 (Desktop Experience) VM for running Check Point SmartConsole. A Custom
Script Extension silently installs SmartConsole from a caller-supplied URL.

## SmartConsole installer (manual-ish step)
The SmartConsole installer requires an **authenticated Check Point download** and cannot be
fetched automatically. Provide `smartconsole_installer_url` (e.g. an Azure Blob **SAS URL**
you upload the installer to) to auto-install. If left empty, the VM still deploys and
install instructions are written to the administrator desktop
(`INSTALL-SmartConsole-README.txt`).

## Access
No public IP by default — connect over **Azure Bastion** (deploy it with the `network` module).

## Key inputs
`resource_group_name`, `location`, `vm_name`, `subnet_id`, `vm_size` (default
`Standard_D2s_v5`), `admin_username`, `admin_password` (from Key Vault),
`smartconsole_installer_url`, `smartconsole_version_label`, `assign_public_ip` (default
`false`), `tags`.

## Key outputs
`vm_id`, `vm_name`, `private_ip_address`, `smartconsole_installed` (bool).

Providers: `hashicorp/azurerm ~> 4.0`.
