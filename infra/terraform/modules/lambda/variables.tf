variable "function_name" { type = string }
variable "role_arn"      { type = string }
variable "zip_path"      { type = string }
variable "runtime"       { type = string }
variable "handler"       { type = string }
variable "env"           { 
    type = map(string) 
    default = {} 
    }