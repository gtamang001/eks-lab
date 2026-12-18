variable "project_name" {
  description = "Project name used for IAM role naming"
  type        = string
}

variable "employee_s3_bucket_arn" {
  type = string
}

variable "employee_s3_object_key" {
  type = string
}