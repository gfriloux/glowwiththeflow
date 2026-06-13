# Flux avec une managed prefix list comme source (`from_prefix_list`).
#
# Un `from_prefix_list` + `to` ouvre une ingress référençant la/les prefix list
# sur le SG de destination.

mock_provider "aws" {}

run "from_prefix_list_ouvre_une_ingress_prefix" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      lb = { name = "load-balancer", type = "nlb" }
    }
    flows = {
      cdn_to_lb_https = { from_prefix_list = ["pl-1234abcd"], to = "lb", port = 443 }
    }
  }

  assert {
    condition     = length(aws_security_group_rule.ingress_from_prefix_list) == 1
    error_message = "Un flux from_prefix_list doit produire une règle ingress prefix_list."
  }

  assert {
    condition     = aws_security_group_rule.ingress_from_prefix_list["cdn_to_lb_https"].prefix_list_ids == tolist(["pl-1234abcd"])
    error_message = "Les prefix_list_ids doivent reprendre la liste from_prefix_list telle quelle."
  }

  assert {
    condition     = length(aws_security_group_rule.flows_ingress) == 0
    error_message = "Un flux from_prefix_list ne doit pas produire de règle ingress SG->SG."
  }
}
