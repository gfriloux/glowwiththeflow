# Flux entre deux security groups (cas `from` + `to`).
#
# Vérifie le coeur du module : un security group par ressource, et pour chaque
# flux SG->SG une paire de règles ingress + egress portée par le bon port.

mock_provider "aws" {}

run "un_security_group_par_ressource" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      lb  = { name = "load-balancer", type = "nlb" }
      app = { name = "application", type = "ec2" }
    }
    flows = {
      lb_to_app_https = { from = "lb", to = "app", port = 443 }
    }
  }

  assert {
    condition     = length(aws_security_group.ressources) == 2
    error_message = "Il doit y avoir exactement un security group par ressource."
  }

  assert {
    condition     = aws_security_group.ressources["app"].name == "dev-sg-app-ec2-infra"
    error_message = "Le nom du SG doit suivre la convention <env>-sg-<clef>-<type>-infra."
  }
}

run "ingress_et_egress_sont_crees" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      lb  = { name = "load-balancer", type = "nlb" }
      app = { name = "application", type = "ec2" }
    }
    flows = {
      lb_to_app_https = { from = "lb", to = "app", port = 443 }
    }
  }

  # Un flux SG->SG produit toujours une règle ingress ET une règle egress.
  assert {
    condition     = length(aws_security_group_rule.flows_ingress) == 1
    error_message = "Un flux from/to doit produire une règle ingress."
  }

  assert {
    condition     = length(aws_security_group_rule.flows_egress) == 1
    error_message = "Un flux from/to doit produire une règle egress."
  }

  assert {
    condition     = aws_security_group_rule.flows_ingress["lb_to_app_https"].type == "ingress"
    error_message = "flows_ingress doit être de type ingress."
  }

  assert {
    condition     = aws_security_group_rule.flows_egress["lb_to_app_https"].type == "egress"
    error_message = "flows_egress doit être de type egress."
  }

  assert {
    condition = (
      aws_security_group_rule.flows_ingress["lb_to_app_https"].from_port == 443 &&
      aws_security_group_rule.flows_ingress["lb_to_app_https"].to_port == 443
    )
    error_message = "Un `port` unique doit ouvrir from_port == to_port == port."
  }

  assert {
    condition     = aws_security_group_rule.flows_ingress["lb_to_app_https"].protocol == "tcp"
    error_message = "Le protocole par défaut doit être tcp."
  }

  # Pas de source CIDR ou prefix_list sur un flux purement SG->SG.
  assert {
    condition     = length(aws_security_group_rule.flows_ingress_cidr) == 0
    error_message = "Un flux from/to ne doit pas générer de règle CIDR."
  }

  assert {
    condition     = length(aws_security_group_rule.ingress_from_prefix_list) == 0
    error_message = "Un flux from/to ne doit pas générer de règle prefix_list."
  }
}

run "plusieurs_flux_produisent_autant_de_paires" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      lb    = { name = "load-balancer", type = "nlb" }
      app   = { name = "application", type = "ec2" }
      cache = { name = "cache", type = "ec2" }
    }
    flows = {
      lb_to_app_https   = { from = "lb", to = "app", port = 443 }
      app_to_cache_6379 = { from = "app", to = "cache", port = 6379 }
    }
  }

  assert {
    condition     = length(aws_security_group_rule.flows_ingress) == 2
    error_message = "Deux flux SG->SG doivent produire deux règles ingress."
  }

  assert {
    condition     = length(aws_security_group_rule.flows_egress) == 2
    error_message = "Deux flux SG->SG doivent produire deux règles egress."
  }
}
