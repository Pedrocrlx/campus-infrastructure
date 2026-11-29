# Campus IT infrastructure

This test stack creates one shared resource group and the frontend Container App. The catalog and loan configuration is commented out for the frontend-only test. It uses an existing Container Apps environment in the same Azure subscription. The subscription must already have the `Microsoft.App` resource provider registered.

Set `name_prefix` in `terraform.tfvars`. For example, `campus-it-qa` creates `campus-it-qa-rg` containing `campus-it-qa-frontend`. The catalog and loan apps use the same resource group when enabled.

The frontend has external HTTPS ingress.

## First deployment

1. Build and publish the frontend image to a registry Azure Container Apps can pull from. Use the image digest in `frontend_image`.
2. Authenticate Terraform to the chosen Azure subscription. Copy `terraform.tfvars.example` to `terraform.tfvars` and fill in the required values.

3. Run the test stack from this directory.

   ```sh
   terraform init
   terraform plan -out=frontend-test.tfplan
   terraform apply frontend-test.tfplan
   curl -fsS "$(terraform output -raw frontend_url)/healthz"
   ```

Terraform stores state locally for this test. Keep the state and plan files private. To deploy another image, update `frontend_image` and run Terraform plan and apply again.
