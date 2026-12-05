locals {
  tags = merge(
    {
      project     = var.project
      post        = var.post
      owner       = var.owner
      environment = var.environment
      managed_by  = "terraform"
    },
    var.extra,
  )
}
