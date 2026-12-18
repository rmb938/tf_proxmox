# Temporary: proves the main apply can upload a snippet over SFTP with no sudo on the host. No VM uses it.
# Remove this file in a follow-up PR once the apply has passed (the delete goes through the API).
resource "proxmox_virtual_environment_file" "sftp_test" {
  content_type = "snippets"
  datastore_id = local.ci_snippets_datastore
  node_name    = "freenas-pm"
  upload_mode  = "sftp"

  source_raw {
    data      = "#cloud-config\n"
    file_name = "sftp-test.yaml"
  }
}
