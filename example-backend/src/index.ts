import 'dotenv/config';
import express, { Request, Response } from 'express';
import Stripe from 'stripe';

// Don't put any keys in code. Use an environment variable (as shown
// here) or secrets vault to supply keys to your integration.
//
// See https://docs.stripe.com/keys-best-practices and find your
// keys at https://dashboard.stripe.com/apikeys.
const stripe = new Stripe(process.env.STRIPE_SECRET_KEY || '', {
  apiVersion: '2025-07-30.basil',
});

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());

app.post(
  '/authenticate',
  async (req: Request, res: Response): Promise<void> => {
    try {
      // Check if user has a session (for demo purposes, using a query parameter)
      const hasSessionPresent =
        req.query.hasSessionPresent !== 'false' &&
        req.body.hasSessionPresent !== false;

      if (!hasSessionPresent) {
        // User has no session - return a specific response
        res.status(401).json({
          error: {
            type: 'no_session_present',
            message: 'No customer session present',
          },
        });
        return;
      }

      const customerSession = await stripe.customerSessions.create({
        customer: process.env.STRIPE_CUSTOMER_ID || '',
        components: {
          buy_button: {
            enabled: true,
          },
          active_entitlements: {
            enabled: true,
          },
          customer_portal: {
            enabled: true,
          },
        } as any,
      });

      console.log('Customer session created:', customerSession);

      res.json({
        clientSecret: customerSession.client_secret,
        expiresAt: customerSession.expires_at,
        customer: customerSession.customer,
      });
    } catch (error) {
      console.error('Error creating customer session:', error);

      if (error instanceof Stripe.errors.StripeError) {
        res.status(400).json({
          error: {
            type: error.type,
            message: error.message,
          },
        });
        return;
      }

      res.status(500).json({
        error: {
          message: 'Internal server error',
        },
      });
    }
  },
);

app.listen(PORT, (): void => {
  console.log(`Server running on port ${PORT}`);
  console.log(`Customer ID: ${process.env.STRIPE_CUSTOMER_ID}`);
});
