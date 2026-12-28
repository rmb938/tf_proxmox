variable "name" {
  type = string
}

variable "image_family" {
  type = string
}

variable "datastore_id" {
  type = string
}

# The CI token only has VM privileges on pool `general` (see README), so every VM it manages must be in it.
# VMs in other pools (e.g. `sensitive`) are applied from the desktop.
variable "pool_id" {
  type = string
}

# Snippets live on their own local dir storage, so the PR plan token's Datastore.Allocate (needed to
# list snippets) covers only them, never the VM disks on datastore_id.
variable "snippets_datastore_id" {
  type = string
}

variable "cpu" {
  type = number
}

variable "memory" {
  type = number
}

variable "network_device_bridge" {
  type = string
}

variable "additional_network_device_bridges" {
  type    = list(string)
  default = []
}

# Static only: the firewall's ipfilter allows just this address (see firewall.tf).
variable "ip_config_ipv4" {
  type = object({
    address = string
    gateway = string
  })

  validation {
    condition     = can(cidrhost(var.ip_config_ipv4.address, 0))
    error_message = "ip_config_ipv4.address must be a static address in CIDR notation, e.g. 192.168.23.10/24."
  }
}

# Extra IPv4 addresses net0 may use besides ip_config_ipv4, added to the firewall's ipfilter set: e.g. a
# keepalived VIP the VM takes over. Plain addresses, no prefix length. Empty for almost every VM.
variable "ipfilter_extra_ipv4" {
  type    = list(string)
  default = []

  validation {
    condition     = alltrue([for a in var.ipfilter_extra_ipv4 : can(regex("^(\\d{1,3}\\.){3}\\d{1,3}$", a)) && can(cidrhost("${a}/32", 0))])
    error_message = "ipfilter_extra_ipv4 entries must be plain IPv4 addresses, e.g. 192.168.23.46."
  }
}

# The /64 that net0's bridge advertises for SLAAC, e.g. 2001:470:c14c:1::/64 on vmbr0v23. The VM's EUI-64
# address in it is added to the firewall's ipfilter set, which drops any other global IPv6 address.
variable "ipv6_slaac_prefix" {
  type = string

  validation {
    condition     = can(regex("^[0-9a-f]{1,4}(:[0-9a-f]{1,4}){3}::/64$", var.ipv6_slaac_prefix))
    error_message = "ipv6_slaac_prefix must be a /64 written as four lowercase groups and ::/64, e.g. 2001:470:c14c:1::/64."
  }
}

# Extra firewall rules for this VM, after the default ones in firewall.tf. Both policies are ACCEPT, so
# these are usually DROPs (or an ACCEPT followed by a DROP to allow-list a port).
variable "firewall_rules" {
  type = list(object({
    type    = string # in or out
    action  = string # ACCEPT, DROP or REJECT
    proto   = optional(string)
    source  = optional(string)
    dest    = optional(string)
    sport   = optional(string)
    dport   = optional(string)
    comment = optional(string)
  }))
  default = []
}

variable "replacement" {
  type = number
}

variable "additional_disks" {
  type    = list(number)
  default = []
}

variable "cloud_config" {
  type    = string
  default = ""
}

variable "hostpci_mappings" {
  type    = list(string)
  default = []
}

variable "ssh_authorized_keys" {
  type = list(string)
  default = [
    # Linux Desktop (1Password "Linux Desktop SSH 2026")
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA6U4hEpn8AyeL1Gr+kHLTcsoHHKuKwRpMEy3vHJjA4g",
    # Linux DevStack VM
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPCGiaxV7RwUW0tez+Qk1kLPRJbbjDcAEGSw0EsARv/c"
  ]
}
