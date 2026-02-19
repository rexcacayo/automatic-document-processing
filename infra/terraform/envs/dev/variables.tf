variable "use_localstack" { 
    type = bool  
}
variable "region"         { 
    type = string 
    }
variable "endpoint_url"   { 
    type = string 
    }
variable "tags" { 
    type = map(string) 
    default = {} 
}

variable "lambda_endpoint_url" {
  type    = string
}