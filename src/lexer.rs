//! Tokenization for the first Rust implementation of Ginger.
//!
//! Positions count Unicode characters (rather than UTF-8 bytes), matching
//! the offsets reported by the current Python tokenizer.
//! Number ranges, type compatibility, and failure effects belong to later
//! compiler stages, not the lexer.

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TokenKind {
    Keyword,
    Identifier,
    Symbol,
    Int,
    Int64,
    Float,
    Newline,
    Eof,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Token {
    pub kind: TokenKind,
    pub text: String,
    pub position: usize,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LexError {
    pub position: usize,
    pub message: String,
}

impl LexError {
    fn new(position: usize, message: impl Into<String>) -> Self {
        Self {
            position,
            message: message.into(),
        }
    }
}

impl std::fmt::Display for LexError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{} at {}", self.message, self.position)
    }
}

impl std::error::Error for LexError {}

const KEYWORDS: &[&str] = &[
    "guarantee",
    "type",
    "typegroup",
    "register",
    "impl",
    "failureset",
    "func",
    "sig",
    "require",
    "failure",
    "return",
    "guarantees",
    "in",
    "when",
    "builtin",
    "resolve",
    "try",
    "catch",
    "let",
    "var",
];

const SINGLE_CHAR_SYMBOLS: &str = "{}():,=.+-*/[]<>";

fn peek(chars: &[char], index: usize) -> Option<char> {
    chars.get(index).copied()
}

fn starts_with_i64(chars: &[char], index: usize) -> bool {
    peek(chars, index) == Some('i')
        && peek(chars, index + 1) == Some('6')
        && peek(chars, index + 2) == Some('4')
}

/// Split source text into tokens without interpreting their values.
///
/// Numeric digits are ASCII for this initial implementation. No integer
/// range check is performed here, even for large source literals.
pub fn tokenize(source: &str) -> Result<Vec<Token>, LexError> {
    let chars: Vec<char> = source.chars().collect();
    let mut tokens = Vec::new();
    let mut i = 0;

    while let Some(current) = peek(&chars, i) {
        let position = i;

        if current == '\n' {
            tokens.push(Token {
                kind: TokenKind::Newline,
                text: "\\n".to_owned(),
                position,
            });
            i += 1;
            continue;
        }

        if current.is_whitespace() {
            i += 1;
            continue;
        }

        if current == '/' && peek(&chars, i + 1) == Some('/') {
            while peek(&chars, i).is_some_and(|c| c != '\n') {
                i += 1;
            }
            continue;
        }

        if current == '-' && peek(&chars, i + 1) == Some('>') {
            tokens.push(Token {
                kind: TokenKind::Symbol,
                text: "->".to_owned(),
                position,
            });
            i += 2;
            continue;
        }

        if current == '|' || SINGLE_CHAR_SYMBOLS.contains(current) {
            tokens.push(Token {
                kind: TokenKind::Symbol,
                text: current.to_string(),
                position,
            });
            i += 1;
            continue;
        }

        if current.is_ascii_digit() {
            while peek(&chars, i).is_some_and(|c| c.is_ascii_digit()) {
                i += 1;
            }

            let mut kind = TokenKind::Int;

            if peek(&chars, i) == Some('.') {
                if !peek(&chars, i + 1).is_some_and(|c| c.is_ascii_digit()) {
                    return Err(LexError::new(
                        position,
                        "Float literal requires digits after '.'",
                    ));
                }

                i += 1;
                while peek(&chars, i).is_some_and(|c| c.is_ascii_digit()) {
                    i += 1;
                }
                kind = TokenKind::Float;
            }

            if matches!(peek(&chars, i), Some('e' | 'E')) {
                i += 1;
                if matches!(peek(&chars, i), Some('+' | '-')) {
                    i += 1;
                }
                if !peek(&chars, i).is_some_and(|c| c.is_ascii_digit()) {
                    return Err(LexError::new(position, "Float exponent requires digits"));
                }
                while peek(&chars, i).is_some_and(|c| c.is_ascii_digit()) {
                    i += 1;
                }
                kind = TokenKind::Float;
            }

            if starts_with_i64(&chars, i) {
                if kind == TokenKind::Float {
                    return Err(LexError::new(
                        position,
                        "i64 suffix requires an integer literal",
                    ));
                }
                i += 3;
                kind = TokenKind::Int64;
                if peek(&chars, i).is_some_and(|c| c.is_alphanumeric() || c == '_') {
                    return Err(LexError::new(position, "invalid i64 literal suffix"));
                }
            }

            tokens.push(Token {
                kind,
                text: chars[position..i].iter().collect(),
                position,
            });
            continue;
        }

        if current.is_alphabetic() || current == '_' {
            i += 1;
            while peek(&chars, i).is_some_and(|c| c.is_alphanumeric() || c == '_') {
                i += 1;
            }

            let text: String = chars[position..i].iter().collect();
            let kind = if KEYWORDS.contains(&text.as_str()) {
                TokenKind::Keyword
            } else {
                TokenKind::Identifier
            };
            tokens.push(Token {
                kind,
                text,
                position,
            });
            continue;
        }

        return Err(LexError::new(
            position,
            format!("Unexpected character '{current}'"),
        ));
    }

    tokens.push(Token {
        kind: TokenKind::Eof,
        text: String::new(),
        position: chars.len(),
    });
    Ok(tokens)
}

#[cfg(test)]
mod tests {
    use super::{LexError, TokenKind, tokenize};

    fn kinds_and_text(source: &str) -> Vec<(TokenKind, String)> {
        tokenize(source)
            .unwrap()
            .into_iter()
            .map(|token| (token.kind, token.text))
            .collect()
    }

    #[test]
    fn tokenizes_the_first_ginger_declaration() {
        use TokenKind::{Eof, Identifier, Int, Keyword, Symbol};
        let tokens = tokenize("var result: Int = 1 + 2").unwrap();

        assert_eq!(
            tokens
                .iter()
                .map(|token| (token.kind, token.text.as_str(), token.position))
                .collect::<Vec<_>>(),
            vec![
                (Keyword, "var", 0),
                (Identifier, "result", 4),
                (Symbol, ":", 10),
                (Identifier, "Int", 12),
                (Symbol, "=", 16),
                (Int, "1", 18),
                (Symbol, "+", 20),
                (Int, "2", 22),
                (Eof, "", 23),
            ]
        );
    }

    #[test]
    fn keeps_keywords_distinct_from_identifiers() {
        use TokenKind::{Eof, Identifier, Keyword};
        assert_eq!(
            kinds_and_text("let var resolve try catch vary"),
            vec![
                (Keyword, "let".to_owned()),
                (Keyword, "var".to_owned()),
                (Keyword, "resolve".to_owned()),
                (Keyword, "try".to_owned()),
                (Keyword, "catch".to_owned()),
                (Identifier, "vary".to_owned()),
                (Eof, String::new()),
            ]
        );
    }

    #[test]
    fn preserves_newlines_but_skips_spaces_and_comments() {
        use TokenKind::{Eof, Identifier, Int, Keyword, Newline, Symbol};
        assert_eq!(
            kinds_and_text("let x: Int = 1 // comment\n\n// another\nx"),
            vec![
                (Keyword, "let".to_owned()),
                (Identifier, "x".to_owned()),
                (Symbol, ":".to_owned()),
                (Identifier, "Int".to_owned()),
                (Symbol, "=".to_owned()),
                (Int, "1".to_owned()),
                (Newline, "\\n".to_owned()),
                (Newline, "\\n".to_owned()),
                (Newline, "\\n".to_owned()),
                (Identifier, "x".to_owned()),
                (Eof, String::new()),
            ]
        );
    }

    #[test]
    fn recognizes_number_forms_without_converting_values() {
        use TokenKind::{Eof, Float, Int, Int64, Symbol};
        assert_eq!(
            kinds_and_text("001 42i64 1.0 1e3 1.5E-2 -2 -> |"),
            vec![
                (Int, "001".to_owned()),
                (Int64, "42i64".to_owned()),
                (Float, "1.0".to_owned()),
                (Float, "1e3".to_owned()),
                (Float, "1.5E-2".to_owned()),
                (Symbol, "-".to_owned()),
                (Int, "2".to_owned()),
                (Symbol, "->".to_owned()),
                (Symbol, "|".to_owned()),
                (Eof, String::new()),
            ]
        );
    }

    #[test]
    fn reports_malformed_numeric_literals() {
        for (source, message) in [
            ("1.", "Float literal requires digits after '.'"),
            ("1e", "Float exponent requires digits"),
            ("1e+", "Float exponent requires digits"),
            ("1.0i64", "i64 suffix requires an integer literal"),
            ("1i64foo", "invalid i64 literal suffix"),
        ] {
            let error = tokenize(source).unwrap_err();
            assert_eq!(error, LexError::new(0, message), "source: {source}");
        }
    }

    #[test]
    fn reports_unexpected_characters() {
        let error = tokenize("var x = @").unwrap_err();
        assert_eq!(error.position, 8);
        assert!(error.message.contains('@'));
    }

    #[test]
    fn positions_count_characters_not_utf8_bytes() {
        use TokenKind::{Eof, Identifier};
        let tokens = tokenize("変数 x").unwrap();
        assert_eq!(tokens[0].kind, Identifier);
        assert_eq!(tokens[0].position, 0);
        assert_eq!(tokens[1].position, 3);
        assert_eq!(tokens[2].kind, Eof);
        assert_eq!(tokens[2].position, 4);
    }

    #[test]
    fn leaves_numeric_range_checks_to_the_type_checker() {
        use TokenKind::Int;
        let tokens = tokenize("9007199254740992").unwrap();
        assert_eq!(tokens[0].kind, Int);
        assert_eq!(tokens[0].text, "9007199254740992");
    }

    #[test]
    fn empty_input_is_only_eof() {
        let tokens = tokenize("").unwrap();
        assert_eq!(tokens.len(), 1);
        assert_eq!(tokens[0].kind, TokenKind::Eof);
        assert_eq!(tokens[0].position, 0);
    }
}
