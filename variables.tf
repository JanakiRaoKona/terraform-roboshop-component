variable "project" {
  default = "roboshop"
}
variable "environment" {
  default = "dev"
}

variable "domain_name" {
  default = "janakiraodevops.online"
}

variable "rule_priority" {
  type = number
}

variable "app_version" {
  default = "v4"
}
# mandatory value 
variable "component" {
  type = string
}
