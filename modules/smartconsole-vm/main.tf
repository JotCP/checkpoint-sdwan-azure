###############################################################################
# smartconsole-vm module
#
# Windows Server 2022 (Desktop Experience) VM for running Check Point
# SmartConsole. A Custom Script Extension silently installs SmartConsole from a
# caller-supplied URL (typically a Blob SAS URL you upload the installer to).
#
# If smartconsole_installer_url is empty, the VM still provisions and the
# install step writes instructions to the administrator desktop instead — the
# SmartConsole installer requires an authenticated Check Point download and
# therefore cannot be fetched automatically.
###############################################################################

locals {
  install_script = templatefile("${path.module}/scripts/install-smartconsole.ps1.tftpl", {
    installer_url = var.smartconsole_installer_url
    version_label = var.smartconsole_version_label
  })
}

resource "azurerm_public_ip" "this" {
  count               = var.assign_public_ip ? 1 : 0
  name                = "pip-${var.vm_name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_network_interface" "this" {
  name                = "nic-${var.vm_name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = var.private_ip_address == "" ? "Dynamic" : "Static"
    private_ip_address            = var.private_ip_address == "" ? null : var.private_ip_address
    public_ip_address_id          = var.assign_public_ip ? azurerm_public_ip.this[0].id : null
  }
}

resource "azurerm_windows_virtual_machine" "this" {
  name                  = var.vm_name
  location              = var.location
  resource_group_name   = var.resource_group_name
  size                  = var.vm_size
  admin_username        = var.admin_username
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.this.id]
  tags                  = var.tags

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = var.os_disk_type
  }

  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-azure-edition"
    version   = "latest"
  }
}

resource "azurerm_virtual_machine_extension" "install_smartconsole" {
  name                       = "install-smartconsole"
  virtual_machine_id         = azurerm_windows_virtual_machine.this.id
  publisher                  = "Microsoft.Compute"
  type                       = "CustomScriptExtension"
  type_handler_version       = "1.10"
  auto_upgrade_minor_version = true
  tags                       = var.tags

  protected_settings = jsonencode({
    commandToExecute = "powershell -ExecutionPolicy Unrestricted -EncodedCommand ${textencodebase64(local.install_script, "UTF-16LE")}"
  })
}
