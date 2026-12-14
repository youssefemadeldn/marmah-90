import { Pipe, PipeTransform, inject } from '@angular/core';
import { LanguageService } from './language.service';

/// `{{ 'clubs' | t }}` in a template. Re-evaluates when the language changes because the service's
/// signal is read inside transform through the pipe's pure flag being false.
@Pipe({ name: 't', pure: false })
export class TPipe implements PipeTransform {
  private readonly language = inject(LanguageService);

  transform(key: string): string {
    this.language.lang();
    return this.language.t(key);
  }
}
