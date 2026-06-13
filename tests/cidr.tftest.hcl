# Flux avec plages CIDR comme source (`from_cidr`) ou destination (`to_cidr`).
#
# Un `from_cidr` ouvre une ingress CIDR sur le SG de destination.
# Un `to_cidr`   ouvre une egress  CIDR sur le SG de source.

mock_provider "aws" {}

run "from_cidr_ouvre_une_ingress_cidr" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      lb = { name = "load-balancer", type = "nlb" }
    }
    flows = {
      clients_to_lb_https = { from_cidr = ["1.1.1.1/32", "2.2.2.2/32"], to = "lb", port = 443 }
    }
  }

  assert {
    condition     = length(aws_security_group_rule.flows_ingress_cidr) == 1
    error_message = "Un flux from_cidr doit produire une règle ingress CIDR."
  }

  assert {
    condition     = aws_security_group_rule.flows_ingress_cidr["clients_to_lb_https"].cidr_blocks == tolist(["1.1.1.1/32", "2.2.2.2/32"])
    error_message = "Les cidr_blocks doivent reprendre la liste from_cidr telle quelle."
  }

  # `from_cidr` n'implique pas de SG source, donc pas de règle ingress SG->SG.
  assert {
    condition     = length(aws_security_group_rule.flows_ingress) == 0
    error_message = "Un flux from_cidr ne doit pas produire de règle ingress SG->SG."
  }
}

run "to_cidr_ouvre_une_egress_cidr" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      app = { name = "application", type = "ec2" }
    }
    flows = {
      app_to_internet_https = { from = "app", to_cidr = ["3.3.3.3/32"], port = 443 }
    }
  }

  assert {
    condition     = length(aws_security_group_rule.flows_egress_cidr) == 1
    error_message = "Un flux to_cidr doit produire une règle egress CIDR."
  }

  assert {
    condition     = aws_security_group_rule.flows_egress_cidr["app_to_internet_https"].cidr_blocks == tolist(["3.3.3.3/32"])
    error_message = "Les cidr_blocks doivent reprendre la liste to_cidr telle quelle."
  }
}
