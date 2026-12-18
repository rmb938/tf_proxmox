# PCI mappings are managed by hand (see README): creating or changing one needs `Mapping.Modify`, which could
# point a mapping at any host device, so CI doesn't get it. These blocks drop the mappings from state without
# deleting them on the host. This file can be deleted once applied.
removed {
  from = proxmox_hardware_mapping_pci.connextx-4

  lifecycle {
    destroy = false
  }
}

removed {
  from = proxmox_hardware_mapping_pci.connextx-4-8

  lifecycle {
    destroy = false
  }
}
