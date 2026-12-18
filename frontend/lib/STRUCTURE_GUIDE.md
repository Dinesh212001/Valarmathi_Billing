# Frontend structure (Thiraa-based)

This Flutter frontend keeps the same top-level organization used in Thiraa, with optional data/state layers added where the module needs them.

- `core/`: app-wide configuration, theme, network client, shared utilities.
- `models/`: typed data models grouped by domain.
- `routing/`: GoRouter routes and the common application shell.
- `screens/`: page-level UI grouped by module.
- `services/`: API and mock data-source implementations.
- `widgets/`: reusable UI components.
- `providers/`: ChangeNotifier state/controllers for modules that need UI state management.
- `repositories/`: data access facade between providers/screens and services.
- `data/`: mock/local seed data.

Provider and repository layers are not required for every screen. Add them only when a module has meaningful loading, mutation, filtering, or multiple data-source logic. Existing backend folder is kept unchanged.
