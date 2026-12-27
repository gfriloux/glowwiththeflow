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

  # Identité AWS de chaque règle produite, pour détecter au plan les flows qui
  # retombent sur la même règle (`InvalidPermission.Duplicate` à l'apply).
  # Seuls les doublons exacts comptent, pas les plages qui se chevauchent.
  # Le garde-fou est la `precondition` de `output.ressources` : une validation
  # de `var.flows` ne peut pas lire ces locals (cycle de dépendances).
  # AWS identifie une règle par SG, sens, protocole, ports et source : une
  # règle par CIDR / prefix list, pas une par flow. Un flow `from` + `to`
  # produit un ingress et un egress de même identité : un seul suffit ici.
  flows_protocol_aliases = { "6" = "tcp", "17" = "udp", "1" = "icmp", "58" = "icmpv6", "all" = "-1" }

  flows_rule_suffix = {
    for key, f in local.flows_normalized :
    key => join(" ", [
      lookup(
        local.flows_protocol_aliases,
        try(tostring(tonumber(f.protocol)), lower(f.protocol)),
        try(tostring(tonumber(f.protocol)), lower(f.protocol))
      ),
      # Pour `-1`, AWS ignore les ports : deux ports différents, même règle.
      contains(["-1", "all"], lower(f.protocol)) ? "tous ports" : "${coalesce(f.from_port, -1)}-${coalesce(f.to_port, -1)}"
    ])
  }

  flows_rule_ids = flatten([
    for key, f in local.flows_normalized : concat(
      f.from != null && f.to != null ? [
        { flow = key, id = "${f.from} -> ${f.to} ${local.flows_rule_suffix[key]}" }
      ] : [],
      [
        for cidr in(f.to != null ? coalesce(f.from_cidr, []) : []) :
        { flow = key, id = "cidr ${cidr} -> ${f.to} ${local.flows_rule_suffix[key]}" }
      ],
      [
        for pl in(f.to != null ? coalesce(f.from_prefix_list, []) : []) :
        { flow = key, id = "prefix list ${pl} -> ${f.to} ${local.flows_rule_suffix[key]}" }
      ],
      [
        for cidr in(f.from != null ? coalesce(f.to_cidr, []) : []) :
        { flow = key, id = "${f.from} -> cidr ${cidr} ${local.flows_rule_suffix[key]}" }
      ]
    )
  ])

  flows_rules_by_id = { for r in local.flows_rule_ids : r.id => r.flow... }

  flows_duplicate_rules = [
    for id, keys in local.flows_rules_by_id :
    "${id} (${join(", ", distinct(keys))})" if length(keys) > 1
  ]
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

  description = "Allow traffic from prefix on ports ${each.value.from_port}-${each.value.to_port}"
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
