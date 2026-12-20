data "terraform_remote_state" "foundation" {
  backend = "remote"

  config = {
    organization = "airgapvault"
    workspaces = {
      name = "01-foundation"
    }
  }
}
