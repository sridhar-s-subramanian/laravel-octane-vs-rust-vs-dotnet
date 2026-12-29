use laravel::model::model;
use laravel::time::Timestamp;
use serde::Deserialize;

#[model]
#[derive(Deserialize)]
pub struct Venue {
    pub id: i64,
    pub name: String,
    pub city: String,
    pub description: String,
    pub created_at: Option<Timestamp>,
    pub updated_at: Option<Timestamp>,
}
