import { CanDeactivateFn } from '@angular/router';

/// A screen that holds unsaved work answers this question itself, in the portal's own language.
export interface HasUnsavedChanges {
  confirmLeave(): boolean;
}

export const unsavedChangesGuard: CanDeactivateFn<HasUnsavedChanges> = (component) =>
  component ? component.confirmLeave() : true;
