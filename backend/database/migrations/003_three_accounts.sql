-- 003 : the three business accounts (safe to run many times)
--   VAL  Valarmathi Industries
--   SRI  Sri Valarmathi Industries              (was "Sri Valarmathi")
--   SFA  Sri Valarmathi Furnitures and Appliances
-- Invoice numbers, quotations etc. stay separate per account (document_sequences).
INSERT INTO business_accounts (code, display_name, legal_name, state_code) VALUES
  ('VAL', 'Valarmathi Industries',                    'Valarmathi Industries',                    '33'),
  ('SRI', 'Sri Valarmathi Industries',                'Sri Valarmathi Industries',                '33'),
  ('SFA', 'Sri Valarmathi Furnitures and Appliances', 'Sri Valarmathi Furnitures and Appliances', '33')
ON CONFLICT (code) DO UPDATE
  SET display_name = EXCLUDED.display_name,
      legal_name   = EXCLUDED.legal_name,
      updated_at   = now();
