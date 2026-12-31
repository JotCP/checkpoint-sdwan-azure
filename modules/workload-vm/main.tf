###############################################################################
# workload-vm module
#
# A small, low-cost Linux VM used as a demo workload: a web application at HQ or
# a client at the Branch. No public IP by default — reached through the Check
# Point gateway (the subnet's default route points at the gateway eth1) or via
# Azure Bastion. The subnet NSG (owned by the network module) governs exposure.
###############################################################################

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
  name                           = "nic-${var.vm_name}"
  location                       = var.location
  resource_group_name            = var.resource_group_name
  ip_forwarding_enabled          = var.enable_ip_forwarding
  accelerated_networking_enabled = false
  tags                           = var.tags

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = var.private_ip_address == "" ? "Dynamic" : "Static"
    private_ip_address            = var.private_ip_address == "" ? null : var.private_ip_address
    public_ip_address_id          = var.assign_public_ip ? azurerm_public_ip.this[0].id : null
  }
}

resource "azurerm_linux_virtual_machine" "this" {
  name                            = var.vm_name
  location                        = var.location
  resource_group_name             = var.resource_group_name
  size                            = var.vm_size
  admin_username                  = var.admin_username
  network_interface_ids           = [azurerm_network_interface.this.id]
  disable_password_authentication = true
  custom_data                     = var.cloud_init == "" ? null : base64encode(var.cloud_init)
  tags                            = var.tags

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.admin_ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = var.os_disk_type
  }

  source_image_reference {
    publisher = var.image.publisher
    offer     = var.image.offer
    sku       = var.image.sku
    version   = var.image.version
  }
}
