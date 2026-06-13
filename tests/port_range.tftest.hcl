# Plage de ports (`port_range`) vs port unique (`port`).
#
# `port`       -> from_port == to_port == port
# `port_range` -> from_port == range.from, to_port == range.to

mock_provider "aws" {}

run "port_unique_replie_from_egale_to" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      app = { name = "application", type = "ec2" }
    }
    flows = {
      clients_to_app_ftp = { from_cidr = ["0.0.0.0/0"], to = "app", port = 21 }
    }
  }

  assert {
    condition = (
      aws_security_group_rule.flows_ingress_cidr["clients_to_app_ftp"].from_port == 21 &&
      aws_security_group_rule.flows_ingress_cidr["clients_to_app_ftp"].to_port == 21
    )
    error_message = "Un `port` unique doit déplier from_port == to_port == port."
  }
}

run "port_range_deplie_from_et_to" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      app = { name = "application", type = "ec2" }
    }
    flows = {
      clients_to_app_pasv = { from_cidr = ["0.0.0.0/0"], to = "app", port_range = { from = 10000, to = 10100 } }
    }
  }

  assert {
    condition = (
      aws_security_group_rule.flows_ingress_cidr["clients_to_app_pasv"].from_port == 10000 &&
      aws_security_group_rule.flows_ingress_cidr["clients_to_app_pasv"].to_port == 10100
    )
    error_message = "Un `port_range` doit déplier from_port == range.from et to_port == range.to."
  }
}
