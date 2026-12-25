# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_08_200000) do
  create_table "audit_logs", force: :cascade do |t|
    t.integer "actor_id"
    t.string "actor_role"
    t.string "action", null: false
    t.string "auditable_type", null: false
    t.integer "auditable_id", null: false
    t.json "audited_changes", default: {}, null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.index ["actor_id"], name: "index_audit_logs_on_actor_id"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable_type_and_auditable_id"
    t.index ["created_at"], name: "index_audit_logs_on_created_at"
  end

  create_table "business_contacts", force: :cascade do |t|
    t.string "business_name"
    t.string "phone_number"
    t.string "category"
    t.integer "avg_hold_time"
    t.datetime "last_called_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "location"
    t.datetime "archived_at"
  end

  create_table "call_disputes", force: :cascade do |t|
    t.integer "call_id", null: false
    t.integer "user_id", null: false
    t.text "reason", null: false
    t.string "status", default: "open", null: false
    t.text "resolution_note"
    t.integer "resolved_by_id"
    t.datetime "resolved_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["call_id"], name: "index_call_disputes_on_call_id", unique: true
    t.index ["resolved_by_id"], name: "index_call_disputes_on_resolved_by_id"
    t.index ["user_id"], name: "index_call_disputes_on_user_id"
  end

  create_table "call_flags", force: :cascade do |t|
    t.integer "call_id", null: false
    t.integer "flagged_by_id", null: false
    t.string "category", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["call_id"], name: "index_call_flags_on_call_id"
    t.index ["flagged_by_id"], name: "index_call_flags_on_flagged_by_id"
  end

  create_table "call_requests", force: :cascade do |t|
    t.integer "user_id"
    t.text "task_description"
    t.integer "business_id"
    t.string "status", default: "pending"
    t.string "priority"
    t.datetime "scheduled_time"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "interpreted_task"
    t.string "provider_name"
    t.text "subscription_details"
    t.boolean "call_started", default: false, null: false
    t.datetime "confirmed_at"
    t.string "calendar_event_id"
    t.text "outcome_summary"
    t.index ["business_id"], name: "index_call_requests_on_business_id"
    t.index ["user_id"], name: "index_call_requests_on_user_id"
  end

  create_table "calls", force: :cascade do |t|
    t.integer "call_request_id"
    t.integer "business_contact_id"
    t.string "callee"
    t.datetime "start_time"
    t.datetime "end_time"
    t.integer "duration"
    t.string "outcome_status"
    t.text "transcript"
    t.string "phone_number_dialed"
    t.string "recording_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["business_contact_id"], name: "index_calls_on_business_contact_id"
    t.index ["call_request_id"], name: "index_calls_on_call_request_id"
  end

  create_table "follow_ups", force: :cascade do |t|
    t.integer "call_request_id", null: false
    t.integer "call_id", null: false
    t.datetime "scheduled_at"
    t.string "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["call_id"], name: "index_follow_ups_on_call_id", unique: true
    t.index ["call_request_id"], name: "index_follow_ups_on_call_request_id"
  end

  create_table "integrations", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "provider", null: false
    t.string "account_email"
    t.string "scopes"
    t.text "access_token"
    t.text "refresh_token"
    t.datetime "expires_at"
    t.string "status", default: "connected", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "provider"], name: "index_integrations_on_user_id_and_provider", unique: true
  end

  create_table "stripe_webhook_events", force: :cascade do |t|
    t.string "stripe_event_id", null: false
    t.string "event_type", null: false
    t.datetime "processed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stripe_event_id"], name: "index_stripe_webhook_events_on_stripe_event_id", unique: true
  end

  create_table "subscriptions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "plan_tier", default: "pro", null: false
    t.string "stripe_customer_id"
    t.string "stripe_subscription_id"
    t.string "status", default: "active", null: false
    t.date "renewal_date"
    t.decimal "price", precision: 8, scale: 2
    t.boolean "cancel_at_period_end", default: false, null: false
    t.string "discount_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "current_period_start"
    t.datetime "stripe_event_created_at"
    t.index ["stripe_subscription_id"], name: "index_subscriptions_on_stripe_subscription_id", unique: true
    t.index ["user_id"], name: "index_subscriptions_on_user_id", unique: true
  end

  create_table "transcripts", force: :cascade do |t|
    t.integer "call_id", null: false
    t.text "full_text"
    t.json "timestamped_segments", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["call_id"], name: "index_transcripts_on_call_id", unique: true
  end

  create_table "usage_records", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "call_id"
    t.string "metric", null: false
    t.integer "quantity", default: 0, null: false
    t.date "billing_period_start", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["call_id"], name: "index_usage_records_on_call_id"
    t.index ["user_id", "billing_period_start", "metric"], name: "idx_on_user_id_billing_period_start_metric_4a047c7c84"
  end

  create_table "update_preferences", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "recap_frequency", default: "off", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "completed_calls", default: false, null: false
    t.boolean "failed_calls", default: false, null: false
    t.index ["user_id"], name: "index_update_preferences_on_user_id", unique: true
  end

  create_table "user_updates", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "title", null: false
    t.string "deduplication_key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "body"
    t.index ["user_id", "deduplication_key"], name: "index_user_updates_on_user_id_and_deduplication_key", unique: true
    t.index ["user_id"], name: "index_user_updates_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "first_name"
    t.string "last_name"
    t.string "email"
    t.string "role", default: "user"
    t.string "phone"
    t.string "preferred_language"
    t.string "subscription_tier", default: "free"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "password_digest"
    t.string "status", default: "active", null: false
    t.string "stripe_customer_id"
    t.datetime "checkout_locked_until"
    t.string "checkout_lock_token"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["stripe_customer_id"], name: "index_users_on_stripe_customer_id", unique: true
  end

  add_foreign_key "call_disputes", "calls"
  add_foreign_key "call_disputes", "users"
  add_foreign_key "call_disputes", "users", column: "resolved_by_id"
  add_foreign_key "call_flags", "calls"
  add_foreign_key "call_flags", "users", column: "flagged_by_id"
  add_foreign_key "follow_ups", "call_requests"
  add_foreign_key "follow_ups", "calls"
  add_foreign_key "integrations", "users"
  add_foreign_key "subscriptions", "users"
  add_foreign_key "transcripts", "calls"
  add_foreign_key "update_preferences", "users"
  add_foreign_key "usage_records", "users"
  add_foreign_key "user_updates", "users"
end
