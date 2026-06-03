## ProductApi and ProductApp Feature Summary

- Build a full Product CRUD application with a .NET Web API backend and a React frontend.
- Store product data in Azure SQL through Entity Framework Core.
- Manage one main entity named Product with the fields `Id`, `Name`, `Sku`, `Price`, `Description`, and `CreatedAt`.

### Backend API Features

- Expose REST endpoints under `api/v1/products` for product management.
- Support `GET /api/v1/products` to return all products ordered by newest `CreatedAt` first.
- Support `GET /api/v1/products/{id}` to return a single product by identifier.
- Support `POST /api/v1/products` to create a new product.
- Support `PUT /api/v1/products/{id}` to update an existing product.
- Support `DELETE /api/v1/products/{id}` to remove a product.
- Return DTOs for list and detail views instead of exposing database entities directly.
- Enforce server-side validation for required fields, maximum lengths, and positive price values.
- Trim and normalize incoming `Name` and `Sku` values before saving.
- Generate `CreatedAt` on the server in UTC.
- Enforce unique `Sku` values at the database level and return a conflict response when duplicates are submitted.
- Return validation problem details for bad requests and not-found responses for missing products.
- Provide Swagger/OpenAPI support for API discovery during development.
- Include a `/health` endpoint for basic service availability checks.
- Configure CORS for the local frontend development ports.

### Data and Persistence Features

- Map the `Products` table with Entity Framework Core.
- Configure `Name` length to 200 characters, `Sku` length to 64 characters, and `Description` length to 2000 characters.
- Persist `Price` as a decimal value.
- Store `CreatedAt` as a UTC value in the database.
- Add a unique index on `Sku` to prevent duplicate catalog items.
- Provide an initial database migration for the product schema.

### Frontend UI Features

- Build a product catalog page in React for browsing and managing products.
- Show products in a table with columns for name, SKU, price, created date, description, and actions.
- Include search filtering by product name or SKU.
- Show loading, empty, and error states in the product list view.
- Provide a create product action that opens a modal form.
- Provide an edit product action that opens the same modal prefilled with the selected product.
- Provide a delete product action that opens a confirmation dialog.
- Refresh the catalog after create, update, or delete actions complete.
- Use a shared typed API client for `GET`, `POST`, `PUT`, and `DELETE` requests.
- Read the API base URL from environment configuration with a local development default.

### Form and Interaction Features

- Validate product inputs in the UI before sending requests.
- Require `Name` and `Sku` values in the form.
- Require `Price` to be greater than zero.
- Allow `Description` to remain optional.
- Display the `CreatedAt` timestamp in edit mode as read-only information.
- Show inline error messages when validation or API requests fail.
- Disable the form while saving and disable the delete dialog while deleting.

### Supporting Quality Features

- Include integration tests for product create, read, update, delete, and validation scenarios.
- Include React component tests for the product modal and delete dialog.
- Use accessible controls and semantic UI structure in the frontend.
