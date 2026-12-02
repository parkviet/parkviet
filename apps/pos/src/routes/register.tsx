import { createFileRoute } from '@tanstack/react-router'
import { RegisterPage } from '../pages/login'

type RegisterSearch = {
  google_action?: 'register'
}

export const Route = createFileRoute('/register')({
  validateSearch: (search: Record<string, unknown>): RegisterSearch => ({
    google_action: search.google_action === 'register' ? 'register' : undefined,
  }),
  component: RegisterPage,
})
