locals {
  flows_normalized = {
    for idx, f in var.flows :
    idx => merge(
      f,
      f.port_range != null ?
      {
        from_port = f.port_range.from
        to_port   = f.port_range.to
      } :
      {
        from_port = f.port
        to_port   = f.port
      }
    )
  }

  flows_from_sg = {
    for idx, f in local.flows_normalized :
    idx => f
    if try(f.from, null) != null && try(f.to, null) != null
  }

  flows_from_cidr = {
    for idx, f in local.flows_normalized :
    idx => f if try(f.from_cidr, null) != null
  }

  flows_to_cidr = {
    for idx, f in local.flows_normalized :
    idx => f if try(f.to_cidr, null) != null
  }

  flows_prefix_list = {
    for idx, f in local.flows_normalized :
    idx => f
    if try(f.from_prefix_list, null) != null && try(f.to, null) != null
  }
}

resource "aws_security_group" "ressources" {
  for_each = var.ressources

  name   = "${var.env}-sg-${each.key}-${each.value.type}-infra"
  vpc_id = var.vpc

  description = "Security flows for ressource ${each.value.name}"
  tags = {
    "Name" = "${var.env}-sg-${each.key}-${each.value.type}-infra"
  }
}

resource "aws_security_group_rule" "flows_ingress" {
  for_each = local.flows_from_sg

  type = "ingress"

  security_group_id        = aws_security_group.ressources[each.value.to].id
  source_security_group_id = aws_security_group.ressources[each.value.from].id

  protocol  = each.value.protocol
  from_port = each.value.from_port
  to_port   = each.value.to_port

  description = "Allow traffic from ${each.value.from} on ports ${each.value.from_port}-${each.value.to_port}"
}

resource "aws_security_group_rule" "flows_ingress_cidr" {
  for_each = local.flows_from_cidr

  type = "ingress"

  security_group_id = aws_security_group.ressources[each.value.to].id
  cidr_blocks       = each.value.from_cidr

  protocol  = each.value.protocol
  from_port = each.value.from_port
  to_port   = each.value.to_port

  description = "Allow traffic from CIDR on ports ${each.value.from_port}-${each.value.to_port}"
}

resource "aws_security_group_rule" "ingress_from_prefix_list" {
  for_each = local.flows_prefix_list

  type = "ingress"

  security_group_id = aws_security_group.ressources[each.value.to].id
  prefix_list_ids   = each.value.from_prefix_list

  protocol  = each.value.protocol
  from_port = each.value.from_port
  to_port   = each.value.to_port

  description = "Allow traffic from preflix on ports ${each.value.from_port}-${each.value.to_port}"
}

resource "aws_security_group_rule" "flows_egress" {
  for_each = local.flows_from_sg

  type = "egress"

  security_group_id        = aws_security_group.ressources[each.value.from].id
  source_security_group_id = aws_security_group.ressources[each.value.to].id

  protocol  = each.value.protocol
  from_port = each.value.from_port
  to_port   = each.value.to_port

  description = "Allow traffic to ${each.value.to} on ports ${each.value.from_port}-${each.value.to_port}"
}

resource "aws_security_group_rule" "flows_egress_cidr" {
  for_each = local.flows_to_cidr

  type = "egress"

  security_group_id = aws_security_group.ressources[each.value.from].id
  cidr_blocks       = each.value.to_cidr

  protocol  = each.value.protocol
  from_port = each.value.from_port
  to_port   = each.value.to_port

  description = "Allow traffic to CIDR on ports ${each.value.from_port}-${each.value.to_port}"
}
