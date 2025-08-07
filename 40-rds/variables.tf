variable "project_name" {
    default = "expense"
  
}

variable "environment" {
    default = "dev"
  
}

variable "common_tags" {
  type = map 
  default = {
    Project = "Expense"
    Environment = "Dev"
    Terraform = "true"
  }
  
}
variable "zone_id" {
  default = "Z04987052ECGSU780E7WV" # Replace with your actual Route 53 zone ID
}

variable "domain_name" {
  default = "sridevsecops.store"
  
}