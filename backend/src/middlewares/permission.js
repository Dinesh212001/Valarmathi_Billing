
const db = require('../config/db');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');

// Supported permission actions and database columns.
// Both short names and can_* names are supported.
const ACTION_COLUMN = {
  view: 'can_view',
  create: 'can_create',
  edit: 'can_edit',
  delete: 'can_delete',

  can_view: 'can_view',
  can_create: 'can_create',
  can_edit: 'can_edit',
  can_delete: 'can_delete',
};

/**
 * MODULE PERMISSION
 *
 * Examples:
 * requireModule('Invoices')
 * requireModule('Invoices', 'create')
 * requireModule('Invoices', 'edit')
 * requireModule('Invoices', 'delete')
 *
 * Owner can access all modules.
 * Permissions are checked from PostgreSQL on every request.
 */
const requireModule = (moduleCode, action = 'view') => {
  const column = ACTION_COLUMN[action];

  if (!column) {
    throw new Error(`Unknown permission action: ${action}`);
  }

  return asyncHandler(async (req, res, next) => {
    // Owner has full access.
    if (req.user && req.user.isOwner) {
      return next();
    }

    // Check whether the user is authenticated.
    if (!req.user || !req.user.id) {
      throw ApiError.unauthorized('Please login');
    }

    // Check the user's module permission.
    const { rows } = await db.query(
      `SELECT 1
         FROM user_module_permissions
        WHERE user_id = $1
          AND module_code = $2
          AND can_view
          AND ${column}`,
      [req.user.id, moduleCode]
    );

    if (rows.length === 0) {
      if (column === 'can_view') {
        throw ApiError.forbidden(
          `${moduleCode} is not available for your role`
        );
      }

      const actionName = column.replace('can_', '');

      throw ApiError.forbidden(
        `You are not allowed to ${actionName} in ${moduleCode}`
      );
    }

    return next();
  });
};

/**
 * ACTION PERMISSION
 *
 * Supports:
 * requireAction('Invoices', 'create')
 * requireAction('Invoices', 'can_create')
 * requireAction('Invoices', 'edit')
 * requireAction('Invoices', 'delete')
 */
const requireAction = (moduleCode, action) => {
  const column = ACTION_COLUMN[action];

  if (!column || column === 'can_view') {
    throw new Error(`Invalid permission action: ${action}`);
  }

  return requireModule(moduleCode, action);
};

/**
 * COMPATIBILITY PERMISSION
 *
 * Supports:
 * requirePermission('Returns', 'can_edit')
 * requirePermission('Products', 'can_create')
 * requirePermission('Inventory', 'can_delete')
 *
 * Also supports short names:
 * requirePermission('Returns', 'edit')
 */
const requirePermission = (moduleCode, permissionColumn) => {
  const action = String(permissionColumn || '').replace(/^can_/, '');

  if (!['view', 'create', 'edit', 'delete'].includes(action)) {
    throw new Error(
      `Invalid permission column: ${permissionColumn}`
    );
  }

  return requireModule(moduleCode, action);
};

/**
 * OWNER-ONLY PERMISSION
 *
 * Used by User Management and other owner-only routes.
 */
const requireOwner = (req, res, next) => {
  if (req.user && req.user.isOwner) {
    return next();
  }

  return next(
    ApiError.forbidden('Only the Owner can do this')
  );
};

// EXPORT ALL PERMISSION FUNCTIONS
module.exports = {
  requireModule,
  requireAction,
  requirePermission,

  // Backward compatibility alias.
  requireModuleAction: requirePermission,

  requireOwner,
};
