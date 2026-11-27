variable "name" {
  type        = string
  description = "Name prefix for all resources"
}
variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}
variable "azs" {
  type        = list(string)
  description = "Availability zones to use"
}
variable "public_subnet_cidrs" {
  type = list(string)
}
variable "private_subnet_cidrs" {
  type = list(string)
}
variable "enable_nat_gateway" {
  type        = bool
  default     = false
  description = "NAT costs money. Keep false unless needed."
}
variable "single_nat_gateway" {
  type        = bool
  default     = true
  description = "One shared NAT (cheaper) vs one per AZ (HA)"
}
variable "tags" {
  type    = map(string)
  default = {}
}
