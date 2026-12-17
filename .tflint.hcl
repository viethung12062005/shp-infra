# Core Terraform rules only: bundled with tflint, so no plugin download is needed.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}
