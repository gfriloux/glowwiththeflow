# Garde-fous de la variable `flows` : chaque validation doit rejeter une
# configuration invalide. On vérifie via expect_failures que var.flows échoue.

mock_provider "aws" {}

# v1 : exactement un parmi `port` / `port_range`.
run "rejette_port_et_port_range_ensemble" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", port = 443, port_range = { from = 1, to = 2 } }
    }
  }

  expect_failures = [var.flows]
}

# v2 : exactement un parmi `from` / `from_cidr` / `from_prefix_list`.
run "rejette_double_source" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", from_cidr = ["1.1.1.1/32"], to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v3 : exactement un parmi `to` / `to_cidr`.
run "rejette_double_destination" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", to_cidr = ["3.3.3.3/32"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v4 : `from` doit référencer une ressource existante.
run "rejette_from_inconnu" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "ghost", to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v5 : `to` doit référencer une ressource existante.
run "rejette_to_inconnu" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "ghost", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v6 : au moins une extrémité ressource — `from_cidr` + `to_cidr` interdit.
run "rejette_from_cidr_et_to_cidr" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["1.1.1.1/32"], to_cidr = ["3.3.3.3/32"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v6 : au moins une extrémité ressource — `from_prefix_list` + `to_cidr` interdit.
run "rejette_from_prefix_list_et_to_cidr" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_prefix_list = ["pl-1234abcd"], to_cidr = ["3.3.3.3/32"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}
