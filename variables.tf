variable "env" {
  type    = string
  default = "dev"
}

variable "ressources" {
  type = map(object({
    name = string
    type = string
  }))
}

variable "flows" {
  type = map(object({
    from             = optional(string)
    from_cidr        = optional(list(string))
    from_prefix_list = optional(list(string))
    to               = optional(string)
    to_cidr          = optional(list(string))
    port             = optional(number)
    port_range = optional(object({
      from = number
      to   = number
    }))
    protocol = optional(string, "tcp")
  }))


  # Validation : soit port, soit port_range
  validation {
    condition = alltrue([
      for f in var.flows :
      (
        (try(f.port, null) != null ? 1 : 0) +
        (try(f.port_range, null) != null ? 1 : 0)
      ) == 1
    ])
    error_message = "Chaque flow doit définir exactement l'un de `flow.port` OU `flow.port_range`."
  }

  # `port` doit être dans la plage valide 0-65535
  validation {
    condition = alltrue([
      for f in var.flows :
      coalesce(try(f.port, null), 0) >= 0 && coalesce(try(f.port, null), 0) <= 65535
    ])
    error_message = "`flows[*].port` doit être compris entre 0 et 65535."
  }

  # `port_range` : bornes dans 0-65535 et from <= to
  validation {
    condition = alltrue([
      for f in var.flows :
      try(f.port_range, null) == null || try(
        f.port_range.from >= 0 && f.port_range.to <= 65535 && f.port_range.from <= f.port_range.to,
        false
      )
    ])
    error_message = "`flows[*].port_range` doit vérifier 0 <= from <= to <= 65535."
  }

  # `protocol` : tcp, udp, icmp, icmpv6 (insensible à la casse) ou un numéro de
  # protocole IANA 0-255, soit ce que le provider AWS sait interpréter pour
  # `aws_security_group_rule`. Une faute de frappe (`tpc`) est refusée au plan.
  # `-1` / `all` (tous protocoles) sont refusés : chaque flow porte un port, or
  # l'API EC2 ignore `from_port`/`to_port` pour ce protocole et ouvre tous les
  # ports.
  validation {
    condition = alltrue([
      for f in var.flows :
      contains(["tcp", "udp", "icmp", "icmpv6"], lower(f.protocol)) ||
      (can(regex("^[0-9]+$", f.protocol)) && try(tonumber(f.protocol) <= 255, false))
    ])
    error_message = "`flows[*].protocol` doit valoir `tcp`, `udp`, `icmp`, `icmpv6` ou un numéro de protocole IANA entre 0 et 255. `-1` / `all` (tous protocoles) sont refusés : un flow porte toujours un port, et AWS ignore les ports pour ce protocole (la règle ouvrirait tous les ports)."
  }

  # Check sur les pré-requis en from
  validation {
    condition = alltrue([
      for f in var.flows :
      (
        (try(f.from, null) != null ? 1 : 0) +
        (try(f.from_cidr, null) != null ? 1 : 0) +
        (try(f.from_prefix_list, null) != null ? 1 : 0)
      ) == 1
      # Une liste vide n'est pas une source : `from_cidr = []` est rejeté.
      && (f.from_cidr == null ? true : length(f.from_cidr) > 0)
      && (f.from_prefix_list == null ? true : length(f.from_prefix_list) > 0)
    ])
    error_message = "Chaque flow doit définir exactement un parmi : from, from_cidr ou from_prefix_list."
  }

  # Check sur les pré-requis en to
  validation {
    condition = alltrue([
      for f in var.flows :
      (
        (try(f.to, null) != null) != (try(f.to_cidr, null) != null)
      )
      # Une liste vide n'est pas une destination : `to_cidr = []` est rejeté.
      && (f.to_cidr == null ? true : length(f.to_cidr) > 0)
    ])
    error_message = "Chaque flow doit définir exactement l'un de `to` OU `to_cidr`."
  }

  # Chaque entrée de `from_cidr` / `to_cidr` doit être un CIDR IPv4 valide.
  # L'IPv6 est refusé : ces listes alimentent `cidr_blocks`, IPv4 uniquement.
  validation {
    condition = alltrue(flatten([
      for f in var.flows : [
        for cidr in concat(coalesce(f.from_cidr, []), coalesce(f.to_cidr, [])) :
        can(cidrhost(cidr, 0)) && !strcontains(cidr, ":")
      ]
    ]))
    error_message = "Chaque entrée de `flows[*].from_cidr` / `flows[*].to_cidr` doit être un CIDR IPv4 valide (ex. `10.0.0.0/8`, `1.1.1.1/32`) ; les CIDR IPv6 ne sont pas supportés."
  }

  # Si `from` est utilisé, la ressource doit exister
  validation {
    condition = alltrue([
      for f in var.flows :
      try(f.from, null) == null || contains(keys(var.ressources), f.from)
    ])
    error_message = "`flows[*].from` doit référencer une clé existante dans var.ressources lorsqu'il est défini."
  }

  # Si `to` est utilisé, la ressource doit exister
  validation {
    condition = alltrue([
      for f in var.flows :
      try(f.to, null) == null || contains(keys(var.ressources), f.to)
    ])
    error_message = "`flows[*].to` doit référencer une clé existante dans var.ressources lorsqu'il est défini."
  }

  # Au moins une extrémité doit être une ressource (SG) : un flux
  # externe→externe (ex. from_cidr + to_cidr) n'a pas de SG à porter la règle.
  validation {
    condition = alltrue([
      for f in var.flows :
      try(f.from, null) != null || try(f.to, null) != null
    ])
    error_message = "Chaque flow doit avoir au moins une extrémité ressource (`from` ou `to`) ; un flux externe→externe (ex. `from_cidr` + `to_cidr`) est interdit."
  }
}

variable "vpc" {
  type = string
}
