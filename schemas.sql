-- Enhanced PostgreSQL Database Schemas for Payment and User Microservices
-- Stripe integration and recurring billing

-- Users table with enhanced information collection
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    
    -- Basic Information
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    date_of_birth DATE,
    
    -- Address Information
    street_address VARCHAR(255),
    city VARCHAR(100),
    state VARCHAR(50),
    postal_code VARCHAR(20),
    country VARCHAR(50) DEFAULT 'US',
    
    -- Business Information (if applicable)
    company_name VARCHAR(255),
    business_type VARCHAR(100),
    tax_id VARCHAR(50),
    
    -- Credit Information
    ssn_last_four VARCHAR(4), -- Last 4 digits of SSN for credit checks
    
    -- Stripe Integration
    stripe_customer_id VARCHAR(255) UNIQUE,
    
    -- Account Management
    email_verified BOOLEAN DEFAULT FALSE,
    phone_verified BOOLEAN DEFAULT FALSE,
    account_status VARCHAR(50) DEFAULT 'active', -- active, suspended, pending
    subscription_path VARCHAR(10), -- 'path_a' or 'path_b'
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    last_login TIMESTAMP WITH TIME ZONE
);

-- Payment Methods table for stored payment methods
CREATE TABLE payment_methods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    stripe_payment_method_id VARCHAR(255) UNIQUE NOT NULL,
    
    -- Payment Method Details
    type VARCHAR(50) NOT NULL, -- card, bank_account, etc.
    last_four VARCHAR(4),
    brand VARCHAR(50), -- visa, mastercard, etc.
    exp_month INTEGER,
    exp_year INTEGER,
    
    -- Status and Preferences
    is_default BOOLEAN DEFAULT FALSE,
    is_active BOOLEAN DEFAULT TRUE,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Subscriptions table for recurring billing
CREATE TABLE subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    stripe_subscription_id VARCHAR(255) UNIQUE NOT NULL,
    
    -- Subscription Details
    plan_type VARCHAR(20) NOT NULL, -- 'path_a' or 'path_b'
    amount_cents INTEGER NOT NULL, -- 9900 for Path A, 4000 for Path B
    currency VARCHAR(3) DEFAULT 'USD',
    interval_type VARCHAR(20) DEFAULT 'month', -- month, year
    interval_count INTEGER DEFAULT 1,
    
    -- Status Management
    status VARCHAR(50) NOT NULL, -- active, canceled, past_due, unpaid
    current_period_start TIMESTAMP WITH TIME ZONE,
    current_period_end TIMESTAMP WITH TIME ZONE,
    cancel_at_period_end BOOLEAN DEFAULT FALSE,
    canceled_at TIMESTAMP WITH TIME ZONE,
    
    -- Trial Information
    trial_start TIMESTAMP WITH TIME ZONE,
    trial_end TIMESTAMP WITH TIME ZONE,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Payments table for transaction history
CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    subscription_id UUID REFERENCES subscriptions(id) ON DELETE SET NULL,
    stripe_payment_intent_id VARCHAR(255) UNIQUE,
    stripe_charge_id VARCHAR(255),
    
    -- Payment Details
    amount_cents INTEGER NOT NULL,
    currency VARCHAR(3) DEFAULT 'USD',
    payment_type VARCHAR(50) NOT NULL, -- subscription, upfront, one_time
    description TEXT,
    
    -- Status Information
    status VARCHAR(50) NOT NULL, -- pending, succeeded, failed, canceled, requires_action
    failure_code VARCHAR(100),
    failure_message TEXT,
    
    -- Payment Method Used
    payment_method_id UUID REFERENCES payment_methods(id) ON DELETE SET NULL,
    last_four VARCHAR(4),
    brand VARCHAR(50),
    
    -- Fraud Detection
    risk_score INTEGER, -- from Stripe Radar
    risk_level VARCHAR(20), -- normal, elevated, highest
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP WITH TIME ZONE
);

-- Upfront Payments table for Path B $1000 charges
CREATE TABLE upfront_payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    payment_id UUID NOT NULL REFERENCES payments(id) ON DELETE CASCADE,
    
    -- Upfront Payment Details
    amount_cents INTEGER NOT NULL DEFAULT 100000, -- $1000
    currency VARCHAR(3) DEFAULT 'USD',
    reason VARCHAR(255) DEFAULT 'Path B Upfront Payment',
    
    -- Status
    status VARCHAR(50) NOT NULL, -- pending, completed, failed, refunded
    refund_amount_cents INTEGER DEFAULT 0,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Webhook Events table for Stripe webhook tracking
CREATE TABLE webhook_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    stripe_event_id VARCHAR(255) UNIQUE NOT NULL,
    
    -- Event Details
    event_type VARCHAR(100) NOT NULL,
    event_data JSONB,
    processed BOOLEAN DEFAULT FALSE,
    processing_attempts INTEGER DEFAULT 0,
    last_processing_error TEXT,
    
    -- Related Records
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    payment_id UUID REFERENCES payments(id) ON DELETE SET NULL,
    subscription_id UUID REFERENCES subscriptions(id) ON DELETE SET NULL,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP WITH TIME ZONE
);

-- Indexes for performance
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_stripe_customer_id ON users(stripe_customer_id);
CREATE INDEX idx_users_subscription_path ON users(subscription_path);

CREATE INDEX idx_payment_methods_user_id ON payment_methods(user_id);
CREATE INDEX idx_payment_methods_stripe_id ON payment_methods(stripe_payment_method_id);
CREATE INDEX idx_payment_methods_default ON payment_methods(user_id, is_default) WHERE is_default = TRUE;

CREATE INDEX idx_subscriptions_user_id ON subscriptions(user_id);
CREATE INDEX idx_subscriptions_stripe_id ON subscriptions(stripe_subscription_id);
CREATE INDEX idx_subscriptions_status ON subscriptions(status);

CREATE INDEX idx_payments_user_id ON payments(user_id);
CREATE INDEX idx_payments_subscription_id ON payments(subscription_id);
CREATE INDEX idx_payments_stripe_payment_intent ON payments(stripe_payment_intent_id);
CREATE INDEX idx_payments_status ON payments(status);
CREATE INDEX idx_payments_created_at ON payments(created_at);

CREATE INDEX idx_upfront_payments_user_id ON upfront_payments(user_id);
CREATE INDEX idx_upfront_payments_payment_id ON upfront_payments(payment_id);

CREATE INDEX idx_webhook_events_stripe_id ON webhook_events(stripe_event_id);
CREATE INDEX idx_webhook_events_type ON webhook_events(event_type);
CREATE INDEX idx_webhook_events_processed ON webhook_events(processed);

-- Triggers for updated_at timestamps
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_payment_methods_updated_at BEFORE UPDATE ON payment_methods
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_subscriptions_updated_at BEFORE UPDATE ON subscriptions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_payments_updated_at BEFORE UPDATE ON payments
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_upfront_payments_updated_at BEFORE UPDATE ON upfront_payments
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_webhook_events_updated_at BEFORE UPDATE ON webhook_events
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Credit Checks table for FCRA compliance and audit trail
CREATE TABLE credit_checks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    
    -- Credit Check Details
    ssn_last_four VARCHAR(4) NOT NULL,
    provider VARCHAR(50) NOT NULL DEFAULT 'experian', -- experian, equifax, transunion
    check_type VARCHAR(20) NOT NULL DEFAULT 'soft_pull', -- soft_pull, hard_pull
    
    -- Request Information
    request_id VARCHAR(255), -- Provider's request ID for tracking
    request_payload JSONB, -- Sanitized request data (no full SSN)
    
    -- Response Information
    fico_score INTEGER, -- FICO score returned
    credit_grade VARCHAR(10), -- A, B, C, D, F
    response_code VARCHAR(20), -- SUCCESS, NO_FILE, ERROR, TIMEOUT
    response_message TEXT,
    response_payload JSONB, -- Full sanitized response
    
    -- Decision Information
    decision VARCHAR(20) NOT NULL, -- path_a, path_b, rejected, manual_review
    decision_reason TEXT,
    manual_review_required BOOLEAN DEFAULT FALSE,
    
    -- Compliance Information
    consent_obtained BOOLEAN NOT NULL DEFAULT TRUE,
    consent_timestamp TIMESTAMP WITH TIME ZONE,
    adverse_action_sent BOOLEAN DEFAULT FALSE,
    adverse_action_date TIMESTAMP WITH TIME ZONE,
    
    -- Processing Information
    processing_time_ms INTEGER, -- Time taken for credit check
    error_details JSONB,
    retry_count INTEGER DEFAULT 0,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP WITH TIME ZONE
);

-- Indexes for credit checks
CREATE INDEX idx_credit_checks_user_id ON credit_checks(user_id);
CREATE INDEX idx_credit_checks_ssn ON credit_checks(ssn_last_four);
CREATE INDEX idx_credit_checks_decision ON credit_checks(decision);
CREATE INDEX idx_credit_checks_provider ON credit_checks(provider);
CREATE INDEX idx_credit_checks_created_at ON credit_checks(created_at);
CREATE INDEX idx_credit_checks_request_id ON credit_checks(request_id);
CREATE INDEX idx_credit_checks_response_code ON credit_checks(response_code);

-- Trigger for credit checks updated_at
CREATE TRIGGER update_credit_checks_updated_at BEFORE UPDATE ON credit_checks
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();