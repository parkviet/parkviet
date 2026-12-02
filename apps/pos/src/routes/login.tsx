import { createFileRoute } from '@tanstack/react-router'
import { safeRedirect } from '../lib/safe-redirect'
import { LoginPage } from '../pages/login'

type LoginSearch = {
  redirect?: string
  google_action?: 'link'
  google_error?: string
}

export const Route = createFileRoute('/login')({
  validateSearch: (search: Record<string, unknown>): LoginSearch => ({
    redirect: safeRedirect(search.redirect) ?? undefined,
    google_action: search.google_action === 'link' ? 'link' : undefined,
    google_error: typeof search.google_error === 'string' ? search.google_error : undefined,
  }),
  component: LoginPage,
})
