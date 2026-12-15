class Delivery < Sequel::Model(:deliveries)
  many_to_one :message
  many_to_one :account
end
