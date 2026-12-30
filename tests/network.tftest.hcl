mock_provider "aws" {
  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "ami-0123456789abcdef0"
    }
  }
}

variables {
  viewer_cidr = "192.0.2.4/32"
}

run "isolated_web" {
  command = plan

  assert {
    condition     = aws_subnet.web.cidr_block == "10.42.1.0/24"
    error_message = "Unexpected subnet."
  }
  assert {
    condition = length(aws_security_group.web.ingress) == 1 && alltrue([
      for rule in aws_security_group.web.ingress :
      rule.protocol == "tcp" && rule.from_port == 80 && rule.to_port == 80 &&
      length(rule.cidr_blocks) == 1 && contains(rule.cidr_blocks, var.viewer_cidr)
    ])
    error_message = "Only one viewer may use HTTP."
  }
  assert {
    condition     = aws_instance.web.metadata_options[0].http_tokens == "required" && aws_instance.web.root_block_device[0].encrypted
    error_message = "Require metadata tokens and encrypted storage."
  }
}

run "reject_world" {
  command = plan
  variables {
    viewer_cidr = "0.0.0.0/0"
  }
  expect_failures = [var.viewer_cidr]
}
