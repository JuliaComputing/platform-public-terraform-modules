# Plans the module against a mocked AWS provider, so it runs without
# credentials: `terraform test` from this directory. Covers that the IRSA trust
# policies are built from the supplied oidc_provider, with no cluster lookup.

mock_provider "aws" {
  override_data {
    target = data.aws_caller_identity.current
    values = { account_id = "111122223333" }
  }
  override_data {
    target = data.aws_partition.current
    values = { partition = "aws" }
  }
  # The mock would otherwise return a random string, which aws_iam_role
  # rejects as a policy. The trust policy's content is checked through
  # local.oidc_provider_arn instead.
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
}

variables {
  name                          = "example-juliahub"
  oidc_provider                 = "oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE"
  iam_connect_policy_json       = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  iam_admin_connect_policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
}

run "trust_uses_supplied_oidc_provider" {
  command = plan

  assert {
    condition     = local.oidc_provider_arn == "arn:aws:iam::111122223333:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE"
    error_message = "the trust policy should federate with the supplied OIDC provider"
  }

  assert {
    condition     = aws_iam_role.bootstrap.name == "example-juliahub-db-bootstrap"
    error_message = "bootstrap role name should come from name"
  }

  assert {
    condition     = length(aws_iam_role.provisioner) == 0
    error_message = "no provisioner role without manage_master_user_password"
  }
}

run "rejects_scheme_in_oidc_provider" {
  command = plan

  variables {
    oidc_provider = "https://oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE"
  }

  expect_failures = [var.oidc_provider]
}
