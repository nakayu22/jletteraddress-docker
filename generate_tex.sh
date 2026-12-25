#!/bin/bash
# Generate LaTeX file from CSV address data
# CSVから宛名データを読み込んでLaTeXファイルを生成するスクリプト
# 出力は常にatena.texに上書きされます
#
# Usage:
#   generate_tex.sh [CSV_FILE] [SENDER_FILE]
#   or use environment variables: CSV_FILE, SENDER_FILE

set -e

# Output file is always atena.tex (will be overwritten)
TEX_FILE='atena.tex'

# Show usage if help is requested (check before argument parsing)
if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    echo "Usage: $0 [CSV_FILE] [SENDER_FILE]"
    echo ""
    echo "Arguments:"
    echo "  CSV_FILE       CSV file with addresses (default: data/addresses.csv)"
    echo "  SENDER_FILE    File with sender information (default: data/sender.txt)"
    echo ""
    echo "Environment variables:"
    echo "  CSV_FILE       Override CSV file path"
    echo "  SENDER_FILE    Override sender file path"
    echo "  FONT           mincho (default), mouhitsu or kaisho"
    echo "  KANJI_NUMBERS  Set to off to print address numbers as they are"
    echo ""
    echo "Note: Output is always written to atena.tex (will be overwritten)"
    echo ""
    echo "Examples:"
    echo "  $0 data/addresses.csv data/sender.txt"
    echo "  CSV_FILE=data/addresses2.csv SENDER_FILE=data/sender2.txt $0"
    exit 0
fi

# Parse command line arguments or use environment variables
if [ $# -ge 1 ]; then
    CSV_FILE="${1:-data/addresses.csv}"
else
    CSV_FILE="${CSV_FILE:-data/addresses.csv}"
fi

if [ $# -ge 2 ]; then
    SENDER_FILE="${2:-data/sender.txt}"
else
    SENDER_FILE="${SENDER_FILE:-data/sender.txt}"
fi

# Font: mincho (default), mouhitsu (brush) or kaisho (pen-style regular script)
case "${FONT:=mincho}" in
    mincho) CLASS_OPTION="" ;;
    mouhitsu|kaisho) CLASS_OPTION="[$FONT]" ;;
    *)
        echo "Error: unknown FONT \"$FONT\" (use mincho, mouhitsu or kaisho)" >&2
        exit 1
        ;;
esac

# Stop if an input file does not exist
#   $1: file, $2: sample file to copy
require_file() {
    if [ ! -f "$1" ]; then
        echo "Error: $1 not found" >&2
        echo "       To start from the sample: cp $2 $1" >&2
        exit 1
    fi
}

# Read sender information from sender.txt
read_sender_info() {
    if [ -f "$SENDER_FILE" ]; then
        # Read lines by line number, skipping comments (lines starting with #)
        # Line 1: name
        # Line 2: address1
        # Line 3: address2 (can be empty)
        # Line 4: postcode
        data_line_num=0
        sendername=""
        senderaddressa=""
        senderaddressb=""
        senderpostcode=""
        
        while IFS= read -r line || [ -n "$line" ]; do
            # Remove the UTF-8 BOM added by some editors
            line="${line#$'\xef\xbb\xbf'}"

            # Trim whitespace
            trimmed_line=$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
            
            # Skip comments
            if [ "${trimmed_line#\#}" != "$trimmed_line" ]; then
                continue
            fi
            
            # Increment data line number for all non-comment lines
            data_line_num=$((data_line_num + 1))
            
            # Assign based on data line number (1-indexed)
            case $data_line_num in
                1)
                    # Name - must not be empty
                    if [ -z "$trimmed_line" ]; then
                        # Empty name line, skip it
                        data_line_num=$((data_line_num - 1))
                        continue
                    fi
                    sendername="$trimmed_line"
                    ;;
                2)
                    # Address1 - must not be empty
                    if [ -z "$trimmed_line" ]; then
                        # Empty address1 line, skip it
                        data_line_num=$((data_line_num - 1))
                        continue
                    fi
                    senderaddressa="$trimmed_line"
                    ;;
                3)
                    # Address2 - can be empty, so we always set it (even if empty)
                    # This allows empty address2 without skipping to postcode
                    senderaddressb="$trimmed_line"
                    ;;
                4)
                    # Postcode - must not be empty
                    if [ -z "$trimmed_line" ]; then
                        # Empty postcode line, skip it
                        data_line_num=$((data_line_num - 1))
                        continue
                    fi
                    senderpostcode="$trimmed_line"
                    ;;
            esac
        done < "$SENDER_FILE"
    fi
}

# Trim leading and trailing whitespace
trim() {
    echo "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

# Convert CSV into one line per record: "<line number> 0x1F <field1> 0x1F ... <field5>"
# Handles quoted fields ("a, b", "" and line breaks), CRLF and the UTF-8 BOM added by Excel
# Unquoted commas after the 5th column are kept as part of the 5th field
parse_csv() {
    LC_ALL=C awk '
        function end_field() { n++; field[n] = value; value = "" }
        function end_record(   i, out) {
            end_field()
            while (n > 5 && field[n] == "") n--
            for (i = 6; i <= n; i++) field[5] = field[5] "," field[i]
            out = start
            for (i = 1; i <= 5; i++) out = out "\037" (i <= n ? field[i] : "")
            print out
            n = 0
        }
        {
            if (NR == 1) sub(/^\357\273\277/, "")
            sub(/\r$/, "")
            if (quoted) value = value " "
            else start = NR
            len = length($0)
            for (pos = 1; pos <= len; pos++) {
                c = substr($0, pos, 1)
                if (quoted) {
                    if (c != "\"") value = value c
                    else if (substr($0, pos + 1, 1) == "\"") { value = value "\""; pos++ }
                    else quoted = 0
                }
                else if (c == "\"" && value == "") quoted = 1
                else if (c == ",") end_field()
                else value = value c
            }
            if (!quoted) end_record()
        }
        END {
            if (quoted) {
                print "Error: " FILENAME " line " start ": closing double quote is missing" > "/dev/stderr"
                exit 1
            }
        }
    ' "$1"
}

# Normalize a postcode to 7 digits: remove hyphens, spaces and the postal mark,
# and convert full-width digits. Prints a warning if the result is not 7 digits.
#   $1: postcode, $2: where it comes from (used in the warning)
normalize_postcode() {
    local code="$1" pair
    for pair in ０0 １1 ２2 ３3 ４4 ５5 ６6 ７7 ８8 ９9; do
        code="${code//${pair%[0-9]}/${pair#"${pair%[0-9]}"}}"
    done
    for pair in - － ー ‐ ‑ – — − ｰ 〒 '　' ' '; do
        code="${code//$pair/}"
    done
    case "$code" in
        [0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
        *)
            echo "Warning: $2: postcode \"$1\" is not 7 digits" >&2
            case "$code" in
                [0-9][0-9][0-9][0-9][0-9][0-9])
                    echo "         A leading 0 may have been removed by a spreadsheet (0$code?)" >&2 ;;
            esac
            ;;
    esac
    echo "$code"
}

# Convert the numbers in an address to kanji for vertical writing
#   1-2-3 -> 一―二―三, 12番 -> 十二番, 101号室 -> 一〇一号室
# - 2-digit numbers use 十, because 一一 looks like 二 in vertical writing
# - Numbers next to a Latin letter (3F, B1) are left as they are
# - Hyphens become ―, because － looks like 一 in vertical writing
# Set KANJI_NUMBERS=off to disable the conversion
kanji_numbers() {
    if [ "$KANJI_NUMBERS" = "off" ]; then
        echo "$1"
        return
    fi
    echo "$1" | LC_ALL=C awk '
        function to_kanji(num,   i, out) {
            if (num ~ /^[1-9][0-9]$/)
                return (num >= 20 ? kanji[substr(num, 1, 1)] : "") "十" (num % 10 ? kanji[num % 10] : "")
            out = ""
            for (i = 1; i <= length(num); i++) out = out kanji[substr(num, i, 1)]
            return out
        }
        BEGIN {
            split("一 二 三 四 五 六 七 八 九", kanji, " "); kanji[0] = "〇"
            split("１ ２ ３ ４ ５ ６ ７ ８ ９", wide, " "); wide[0] = "０"
        }
        {
            for (i = 0; i <= 9; i++) gsub(wide[i], i)
            # Hyphens between numbers; a long vowel mark is often typed instead
            while (match($0, /[0-9](-|－|−|‐|‑|–|—|─|ー|ｰ)[0-9]/))
                $0 = substr($0, 1, RSTART) "―" substr($0, RSTART + RLENGTH - 1)
            # Hyphens next to a number on one side only, such as A-201
            while (match($0, /[0-9](-|－|−|‐|‑)/))
                $0 = substr($0, 1, RSTART) "―" substr($0, RSTART + RLENGTH)
            while (match($0, /(-|－|−|‐|‑)[0-9]/))
                $0 = substr($0, 1, RSTART - 1) "―" substr($0, RSTART + RLENGTH - 1)

            out = ""; rest = $0
            while (match(rest, /[0-9]+/)) {
                num = substr(rest, RSTART, RLENGTH)
                out = out substr(rest, 1, RSTART - 1)
                rest = substr(rest, RSTART + RLENGTH)
                if (out ~ /[A-Za-z]$/ || rest ~ /^[A-Za-z]/) out = out num
                else out = out to_kanji(num)
            }
            print out rest
        }
    '
}

# Escape LaTeX special characters
# Backslashes are replaced with a placeholder first, because the other
# replacements add backslashes and braces of their own
escape_latex() {
    local bs=$'\001'
    echo "$1" | sed 's/\\/'"$bs"'/g; s/[{}$&#_%]/\\&/g; s/\^/\\^{}/g; s/~/\\textasciitilde{}/g; s/</\\textless{}/g; s/>/\\textgreater{}/g; s/|/\\textbar{}/g; s/'"$bs"'/\\textbackslash{}/g'
}

# Build the renmei (multiple names) command from a semicolon separated name list
# Prints nothing if the name does not contain a semicolon
#   $1: names, e.g. "山田　太郎;花子" or "鈴木　一郎:様;美咲:様"
#       (surname and given name are separated by a full-width or half-width space)
#   $2: honorific for names without the ":honorific" part
#   $3: honorific for names with an empty ":honorific" part
build_renmei_cmd() {
    local names="$1" honorific="$2" empty_honorific="$3"
    local columns="" effective_surname=""
    local name_part name_item honorific_item given_name column
    local -a name_list

    case "$names" in
        *\;*) ;;
        *) return 0 ;;
    esac

    IFS=';' read -ra name_list <<< "$names"
    for name_part in "${name_list[@]}"; do
        name_part=$(trim "$name_part")
        if [ -z "$name_part" ]; then
            continue
        fi

        # Split "name:honorific"
        case "$name_part" in
            *:*)
                IFS=':' read -r name_item honorific_item _ <<< "$name_part"
                name_item=$(trim "$name_item")
                honorific_item=$(trim "$honorific_item")
                honorific_item=${honorific_item:-$empty_honorific}
                ;;
            *)
                name_item="$name_part"
                honorific_item="$honorific"
                ;;
        esac

        # Split "surname given_name"
        name_item="${name_item//　/ }"
        case "$name_item" in
            *" "*)
                effective_surname="${name_item%% *}"
                given_name=$(trim "${name_item#* }")
                column="\\renmeiname"
                ;;
            *)
                # No surname: leave a space matching the surname of the previous person
                given_name="$name_item"
                column="\\renmeinamewithspace"
                ;;
        esac

        column="${column}{$(escape_latex "$effective_surname")}{$(escape_latex "$given_name")}{$(escape_latex "$honorific_item")}"

        # Columns are laid out from left to right, so the first person comes last (rightmost)
        columns="${column}${columns}"
    done

    echo "\\renmei{${columns}}"
}

# Generate LaTeX file
generate_tex() {
    csv_records=$(parse_csv "$CSV_FILE") || exit 1

    # Process sender name for renmei
    sender_renmei_cmd=$(build_renmei_cmd "$sendername" "" "")
    
    senderpostcode=$(normalize_postcode "$senderpostcode" "$SENDER_FILE")

    # Escape sender info (for non-renmei case or address fields)
    if [ -z "$sender_renmei_cmd" ]; then
        # Single name - escape normally
        sendername_escaped=$(escape_latex "$sendername")
        sender_name_output="${sendername_escaped}"
    else
        # Renmei - use the command directly (no escaping needed for LaTeX command)
        sender_name_output="${sender_renmei_cmd}"
    fi
    
    senderaddressa_escaped=$(escape_latex "$(kanji_numbers "$senderaddressa")")
    senderaddressb_escaped=$(escape_latex "$(kanji_numbers "$senderaddressb")")
    senderpostcode_escaped=$(escape_latex "$senderpostcode")
    
    # Write header
    cat > "$TEX_FILE" <<EOF
\\documentclass${CLASS_OPTION}{jletteraddress}

% Sender's information (差出人情報)
\\sendername{${sender_name_output}}
\\senderaddressa{${senderaddressa_escaped}}
\\senderaddressb{${senderaddressb_escaped}}
\\senderpostcode{${senderpostcode_escaped}}

\\begin{document}
EOF

    # Read CSV and generate addresses
    # Skip header line and empty lines
    address_count=0
    while IFS=$'\037' read -r line_num name honorific postcode address1 address2; do
        # Skip header line
        if [ "$name" = "name" ] || [ -z "$name" ]; then
            continue
        fi
        
        # Trim whitespace
        name=$(echo "$name" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        honorific=$(echo "$honorific" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        postcode=$(echo "$postcode" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        address1=$(echo "$address1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        address2=$(echo "$address2" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        
        # Skip empty rows
        if [ -z "$name" ]; then
            continue
        fi
        
        postcode=$(normalize_postcode "$postcode" "$CSV_FILE line $line_num ($name)")

        # Use default honorific if empty
        honorific=${honorific:-'様'}
        
        # Check if name contains semicolon (renmei - multiple names)
        renmei_cmd=$(build_renmei_cmd "$name" "$honorific" "様")
        if [ -n "$renmei_cmd" ]; then
            # Escape other fields
            postcode_escaped=$(escape_latex "$postcode")
            address1_escaped=$(escape_latex "$(kanji_numbers "$address1")")
            address2_escaped=$(escape_latex "$(kanji_numbers "$address2")")
            
            # Append address to file (honorific is empty for renmei)
            cat >> "$TEX_FILE" <<EOF
  % Recipient: ${name} (renmei)
  \\addaddress
      {${renmei_cmd}}
      {}
      {${postcode_escaped}}
      {${address1_escaped}}
      {${address2_escaped}}

EOF
        else
            # Single name (existing behavior)
            # Escape LaTeX special characters
            name_escaped=$(escape_latex "$name")
            honorific_escaped=$(escape_latex "$honorific")
            postcode_escaped=$(escape_latex "$postcode")
            address1_escaped=$(escape_latex "$(kanji_numbers "$address1")")
            address2_escaped=$(escape_latex "$(kanji_numbers "$address2")")
            
            # Append address to file
            cat >> "$TEX_FILE" <<EOF
  % Recipient: ${name_escaped}
  \\addaddress
      {${name_escaped}}
      {${honorific_escaped}}
      {${postcode_escaped}}
      {${address1_escaped}}
      {${address2_escaped}}

EOF
        fi
        address_count=$((address_count + 1))
    done <<< "$csv_records"
    
    # Close document
    echo "\\end{document}" >> "$TEX_FILE"
    
    if [ $address_count -eq 0 ]; then
        echo "Warning: No addresses found in $CSV_FILE" >&2
    else
        echo "Generated $TEX_FILE with $address_count address(es)"
    fi
}

# Main execution
require_file "$SENDER_FILE" data/sender.example.txt
require_file "$CSV_FILE" data/addresses.example.csv
read_sender_info
generate_tex

