// Simple numbering for non-book documents
#let equation-numbering = "(1)"
#let callout-numbering = "1"
#let subfloat-numbering(n-super, subfloat-idx) = {
  numbering("1a", n-super, subfloat-idx)
}

// Theorem configuration for theorion
// Simple numbering for non-book documents (no heading inheritance)
#let theorem-inherited-levels = 0

// Theorem numbering format (can be overridden by extensions for appendix support)
// This function returns the numbering pattern to use
#let theorem-numbering(loc) = "1.1"

// Default theorem render function
#let theorem-render(prefix: none, title: "", full-title: auto, body) = {
  if full-title != "" and full-title != auto and full-title != none {
    strong[#full-title.]
    h(0.5em)
  }
  body
}
// Some definitions presupposed by pandoc's typst output.
#let content-to-string(content) = {
  if content.has("text") {
    content.text
  } else if content.has("children") {
    content.children.map(content-to-string).join("")
  } else if content.has("body") {
    content-to-string(content.body)
  } else if content == [ ] {
    " "
  }
}

#let horizontalrule = line(start: (25%,0%), end: (75%,0%))

#let endnote(num, contents) = [
  #stack(dir: ltr, spacing: 3pt, super[#num], contents)
]

#show terms.item: it => block(breakable: false)[
  #text(weight: "bold")[#it.term]
  #block(inset: (left: 1.5em, top: -0.4em))[#it.description]
]

// Some quarto-specific definitions.

#show raw.where(block: true): set block(
    fill: luma(230),
    width: 100%,
    inset: 8pt,
    radius: 2pt
  )

#let block_with_new_content(old_block, new_content) = {
  let fields = old_block.fields()
  let _ = fields.remove("body")
  if fields.at("below", default: none) != none {
    // TODO: this is a hack because below is a "synthesized element"
    // according to the experts in the typst discord...
    fields.below = fields.below.abs
  }
  block.with(..fields)(new_content)
}

#let empty(v) = {
  if type(v) == str {
    // two dollar signs here because we're technically inside
    // a Pandoc template :grimace:
    v.matches(regex("^\\s*$")).at(0, default: none) != none
  } else if type(v) == content {
    if v.at("text", default: none) != none {
      return empty(v.text)
    }
    for child in v.at("children", default: ()) {
      if not empty(child) {
        return false
      }
    }
    return true
  }

}

// Subfloats
// This is a technique that we adapted from https://github.com/tingerrr/subpar/
#let quartosubfloatcounter = counter("quartosubfloatcounter")

#let quarto_super(
  kind: str,
  caption: none,
  label: none,
  supplement: str,
  position: none,
  subcapnumbering: "(a)",
  body,
) = {
  context {
    let figcounter = counter(figure.where(kind: kind))
    let n-super = figcounter.get().first() + 1
    set figure.caption(position: position)
    [#figure(
      kind: kind,
      supplement: supplement,
      caption: caption,
      {
        show figure.where(kind: kind): set figure(numbering: _ => {
          let subfloat-idx = quartosubfloatcounter.get().first() + 1
          subfloat-numbering(n-super, subfloat-idx)
        })
        show figure.where(kind: kind): set figure.caption(position: position)

        show figure: it => {
          let num = numbering(subcapnumbering, n-super, quartosubfloatcounter.get().first() + 1)
          show figure.caption: it => block({
            num.slice(2) // I don't understand why the numbering contains output that it really shouldn't, but this fixes it shrug?
            [ ]
            it.body
          })

          quartosubfloatcounter.step()
          it
          counter(figure.where(kind: it.kind)).update(n => n - 1)
        }

        quartosubfloatcounter.update(0)
        body
      }
    )#label]
  }
}

// callout rendering
// this is a figure show rule because callouts are crossreferenceable
#show figure: it => {
  if type(it.kind) != str {
    return it
  }
  let kind_match = it.kind.matches(regex("^quarto-callout-(.*)")).at(0, default: none)
  if kind_match == none {
    return it
  }
  let kind = kind_match.captures.at(0, default: "other")
  kind = upper(kind.first()) + kind.slice(1)
  // now we pull apart the callout and reassemble it with the crossref name and counter

  // when we cleanup pandoc's emitted code to avoid spaces this will have to change
  let old_callout = it.body.children.at(1).body.children.at(1)
  let old_title_block = old_callout.body.children.at(0)
  let children = old_title_block.body.body.children
  let old_title = if children.len() == 1 {
    children.at(0)  // no icon: title at index 0
  } else {
    children.at(1)  // with icon: title at index 1
  }

  // TODO use custom separator if available
  // Use the figure's counter display which handles chapter-based numbering
  // (when numbering is a function that includes the heading counter)
  let callout_num = it.counter.display(it.numbering)
  let new_title = if empty(old_title) {
    [#kind #callout_num]
  } else {
    [#kind #callout_num: #old_title]
  }

  let new_title_block = block_with_new_content(
    old_title_block,
    block_with_new_content(
      old_title_block.body,
      if children.len() == 1 {
        new_title  // no icon: just the title
      } else {
        children.at(0) + new_title  // with icon: preserve icon block + new title
      }))

  align(left, block_with_new_content(old_callout,
    block(below: 0pt, new_title_block) +
    old_callout.body.children.at(1)))
}

// 2023-10-09: #fa-icon("fa-info") is not working, so we'll eval "#fa-info()" instead
#let callout(body: [], title: "Callout", background_color: rgb("#dddddd"), icon: none, icon_color: black, body_background_color: white) = {
  block(
    breakable: false, 
    fill: background_color, 
    stroke: (paint: icon_color, thickness: 0.5pt, cap: "round"), 
    width: 100%, 
    radius: 2pt,
    block(
      inset: 1pt,
      width: 100%, 
      below: 0pt, 
      block(
        fill: background_color,
        width: 100%,
        inset: 8pt)[#if icon != none [#text(icon_color, weight: 900)[#icon] ]#title]) +
      if(body != []){
        block(
          inset: 1pt, 
          width: 100%, 
          block(fill: body_background_color, width: 100%, inset: 8pt, body))
      }
    )
}


// syntax highlighting functions from skylighting:
/* Function definitions for syntax highlighting generated by skylighting: */
#let EndLine() = raw("\n")
#let Skylighting(fill: none, number: false, start: 1, sourcelines) = {
   let blocks = []
   let lnum = start - 1
   let bgcolor = rgb("#f1f3f5")
   for ln in sourcelines {
     if number {
       lnum = lnum + 1
       blocks = blocks + box(width: if start + sourcelines.len() > 999 { 30pt } else { 24pt }, text(fill: rgb("#aaaaaa"), [ #lnum ]))
     }
     blocks = blocks + ln + EndLine()
   }
   block(fill: bgcolor, width: 100%, inset: 8pt, radius: 2pt, blocks)
}
#let AlertTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let AnnotationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let AttributeTok(s) = text(fill: rgb("#657422"),raw(s))
#let BaseNTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let BuiltInTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let CharTok(s) = text(fill: rgb("#20794d"),raw(s))
#let CommentTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let CommentVarTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ConstantTok(s) = text(fill: rgb("#8f5902"),raw(s))
#let ControlFlowTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let DataTypeTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DecValTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DocumentationTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ErrorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let ExtensionTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let FloatTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let FunctionTok(s) = text(fill: rgb("#4758ab"),raw(s))
#let ImportTok(s) = text(fill: rgb("#00769e"),raw(s))
#let InformationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let KeywordTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let NormalTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let OperatorTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let OtherTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let PreprocessorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let RegionMarkerTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let SpecialCharTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let SpecialStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let StringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let VariableTok(s) = text(fill: rgb("#111111"),raw(s))
#let VerbatimStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let WarningTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))



#let article(
  title: none,
  subtitle: none,
  authors: none,
  keywords: (),
  date: none,
  abstract-title: none,
  abstract: none,
  thanks: none,
  cols: 1,
  lang: "en",
  region: "US",
  font: none,
  fontsize: 11pt,
  title-size: 1.5em,
  subtitle-size: 1.25em,
  heading-family: none,
  heading-weight: "bold",
  heading-style: "normal",
  heading-color: black,
  heading-line-height: 0.65em,
  mathfont: none,
  codefont: none,
  linestretch: 1,
  sectionnumbering: none,
  linkcolor: none,
  citecolor: none,
  filecolor: none,
  toc: false,
  toc_title: none,
  toc_depth: none,
  toc_indent: 1.5em,
  doc,
) = {
  // Set document metadata for PDF accessibility
  set document(title: title, keywords: keywords)
  set document(
    author: authors.map(author => content-to-string(author.name)).join(", ", last: " & "),
  ) if authors != none and authors != ()
  set par(
    justify: true,
    leading: linestretch * 0.65em
  )
  set text(lang: lang,
           region: region,
           size: fontsize)
  set text(font: font) if font != none
  show math.equation: set text(font: mathfont) if mathfont != none
  show raw: set text(font: codefont) if codefont != none

  set heading(numbering: sectionnumbering)

  show link: set text(fill: rgb(content-to-string(linkcolor))) if linkcolor != none
  show ref: set text(fill: rgb(content-to-string(citecolor))) if citecolor != none
  show link: this => {
    if filecolor != none and type(this.dest) == label {
      text(this, fill: rgb(content-to-string(filecolor)))
    } else {
      text(this)
    }
   }

  place(
    top,
    float: true,
    scope: "parent",
    clearance: 4mm,
    block(below: 1em, width: 100%)[

      #if title != none {
        align(center, block(inset: 2em)[
          #set par(leading: heading-line-height) if heading-line-height != none
          #set text(font: heading-family) if heading-family != none
          #set text(weight: heading-weight)
          #set text(style: heading-style) if heading-style != "normal"
          #set text(fill: heading-color) if heading-color != black

          #text(size: title-size)[#title #if thanks != none {
            footnote(thanks, numbering: "*")
            counter(footnote).update(n => n - 1)
          }]
          #(if subtitle != none {
            parbreak()
            text(size: subtitle-size)[#subtitle]
          })
        ])
      }

      #if authors != none and authors != () {
        let count = authors.len()
        let ncols = calc.min(count, 3)
        grid(
          columns: (1fr,) * ncols,
          row-gutter: 1.5em,
          ..authors.map(author =>
              align(center)[
                #author.name \
                #author.affiliation \
                #author.email
              ]
          )
        )
      }

      #if date != none {
        align(center)[#block(inset: 1em)[
          #date
        ]]
      }

      #if abstract != none {
        block(inset: 2em)[
        #text(weight: "semibold")[#abstract-title] #h(1em) #abstract
        ]
      }
    ]
  )

  if toc {
    let title = if toc_title == none {
      auto
    } else {
      toc_title
    }
    block(above: 0em, below: 2em)[
    #outline(
      title: toc_title,
      depth: toc_depth,
      indent: toc_indent
    );
    ]
  }

  doc
}

#set table(
  inset: 6pt,
  stroke: none
)
#import "@preview/fontawesome:0.5.0": *
#let brand-color = (:)
#let brand-color-background = (:)
#let brand-logo = (:)

#set page(
  paper: "a4",
  margin: (x: 2cm,y: 1cm,),
  numbering: "1",
  columns: 1,
)

#show: doc => article(
  title: [Uracil methods comparison],
  date: [29 November 2026],
  fontsize: 11pt,
  toc: true,
  toc_title: [Table of contents],
  toc_depth: 5,
  doc,
)

#heading(level: 1, numbering: none)[]
<section>
= Research question What are we trying to estimate?
<research-question-what-are-we-trying-to-estimate>
== Notation and experimental design
<notation-and-experimental-design>
The concentration of native uracil in plasma sample $i$ is denoted by $C_i$. Each plasma sample is analyzed using LC-MS/MS and CE-UV.

LC-MS/MS uses isotopically labelled uracil U+3 as a surrogate analyte and U+6 as an internal standard. CE-UV uses U+3 for standard addition but cannot distinguish between native uracil and the added surrogate analyte.

The concentration of the U+3 stock solution is denoted by $S$. Its uncertainty in preparation is retained as a model parameter because the same stock solution is used for both calibration procedures (see #ref(<sec-measure>, supplement: [Section])).

The principal quantities are:

- $\( C_i \)$: native uracil concentration in each plasma sample $i$.
- $\( S \)$: U+3 stock concentration.
- $\( I_6 \)$: U+6 concentration used as the LC-MS/MS internal standard.
- $\( alpha_m \, beta_m \, sigma_m \)$: intercept, slope and residual standard deviation for the given analytical method $m$.

== LC-MS/MS: surrogate-analyte calibration
<lc-msms-surrogate-analyte-calibration>
=== Calibration model
<calibration-model>
The LC-MS/MS calibration is based on the relationship between the concentration ratio of U+3 to U+6 and the corresponding measured signal ratio expressed as the peak area ratio.

For calibration standard $l$, the concentration ratio is

$ x_l^(upright(c a l)) = C_(3 \, l) / I_6 = frac(d_l S, I_6) \, $

where $d_l$ represents the known dilution factor applied to the U+3 ($S$) stock solution.

The measured signal ratio is

$ r_l^(upright(c a l)) = A_(3 \, l) / A_(6 \, l) \, $

where $A_(3 \, l)$ and $A_(6 \, l)$ are the measured peak areas of U+3 and U+6, respectively.

The calibration response is modeled as

$ r_l^(upright(c a l)) tilde.op "Normal" (alpha_(upright(L C)) beta_(upright(L C)) x_l^(upright(c a l)) \, sigma_(upright(L C))) . $

The calibration parameters are shared across all calibration standards.

=== Quantification of native uracil
<quantification-of-native-uracil>
For an unknown plasma sample, the measured response is the ratio of native uracil to the U+6 internal standard:

$ r_i^(upright(L C)) = A_(0 \, i) / A_(6 \, i) . $

Because U+3 is used as a surrogate analyte, the calibration relationship can be applied to native uracil under the assumption of a similar response factor.

The unknown-sample response is modeled using the same calibration parameters ($alpha_(L C) \, beta_(L C) \, sigma_(L C)$):

$ r_i^(upright(L C)) tilde.op "Normal" (alpha_(upright(L C)) + beta_(upright(L C)) x_i^(upright(L C)) \, sigma_(upright(L C))) . $

This formulation propagates uncertainty in the calibration parameters into the inferred plasma concentrations rather than treating the estimated calibration line as known.

== CE-UV: standard-addition calibration
<ce-uv-standard-addition-calibration>
=== Concentration after standard addition
<concentration-after-standard-addition>
The initial plasma aliquot has volume $V_(0 \, i)$ and contains an unknown native uracil concentration $C_i$.

A volume $v_(i k)$ of the U+3 stock solution with concentration ($S$) is added during the standard-addition step ($k$).

Because CE-UV cannot distinguish native uracil from U+3, the total uracil concentration after addition is

$ C_(i k)^(upright(t o t a l)) = frac(C_i V_(0 \, i) + S v_(i k), V_(0 \, i) + v_(i k)) . $

The corresponding total volume is

$ V_(i k) = V_(0 \, i) + v_(i k) . $

Importantly, $v_(i k)$ denotes the cumulative volume of U+3 added up to step (k), not merely the volume of the latest addition.

The zero-addition measurement is retained as an observation to keep the data symmetrical along added concentrations and their responses:

$ v_(i 0) = 0 \, #h(2em) C_(i 0)^(upright(t o t a l)) = C_i . $

=== Standard-addition response model
<standard-addition-response-model>
Let $y_(i k)^(upright(C E))$ denote the measured CE-UV response for sample $\( i \)$ after standard-addition step $\( k \)$.

The response is modeled as

$ y_(i k)^(upright(C E)) tilde.op "Normal" (alpha_(upright(C E)) + beta_(upright(C E)) C_(i k)^(upright(t o t a l)) \, sigma_(upright(C E))) . $

The intercept, slope and residual standard deviation are shared across samples and standard-addition steps; however, they are different from the surrogate analyte calibration parameters.

The model jointly estimates the unknown initial concentrations $C_i$ and the CE-UV calibration parameters ($alpha_(C E) \, beta_(C E) \, sigma_(C E)$).

== Measurement error in the calibration standard
<sec-measure>
Both analytical approaches rely on the same U+3 stock solution. Therefore, uncertainty in its actual concentration represents a shared source of measurement uncertainty. This uncertainty is incorporated into the model using a common multiplicative scaling factor $eta$, which is propagated through the respective dilution schemes used to prepare the LC-MS/MS calibration standards and CE-UV standard additions.

The actual stock concentration $S_(upright(t r u e))$ is expressed as:

$ S_(upright(t r u e)) = S_(upright(n o m)) exp \( eta \) \, $

where $S_(upright(n o m))$ is the nominal stock concentration and $eta$ represents the logarithmic deviation of the actual concentration from its nominal value. The uncertainty is described by a zero-centered normal prior on the logarithmic scale:

$ eta tilde.op cal(N) \( 0 \, sigma_S \) . $

Accordingly, the actual U+3 concentrations used in the two analytical procedures are:

$ x_(upright(L C))^(upright(c a l)) = x_(upright(L C \, n o m))^(upright(c a l)) exp \( eta \) \, $

$ s_(upright(C E))^(upright(t r u e)) = s_(upright(C E \, n o m)) exp \( eta \) . $

The same scaling factor is applied to both procedures, preserving the covariance arising from their common stock solution. Consequently, uncertainty in the stock concentration can affect the inferred absolute concentrations while largely cancelling in the relative comparison between the two methods.

== Joint model
<joint-model>
The two analytical methods share the latent native uracil concentration $\( C_i \)$ and the uncertain U+3 stock concentration $\( S_(upright(t r u e)) \)$.

The shared concentration parameter connects the two measurement models through a multiplicative method bias on the logarithmic scale, represented by $delta$, rather than assuming that both methods necessarily yield identical concentrations:

$ C_i^(upright(C E)) = C_i \, #h(2em) C_i^(upright(L C)) = C_i exp \( delta \) . $

Here, $delta = 0$ corresponds to agreement between the methods, whereas positive and negative values indicate systematically higher and lower LC-MS/MS concentrations, respectively, relative to CE-UV (see #ref(<sec-compare>, supplement: [Section])).

The complete likelihood can be expressed as:

$  & cal(L) \( upright(bold(r))^(upright(c a l)) \, upright(bold(r))^(upright(L C)) \, upright(bold(y))^(upright(C E)) divides bold(theta) \)\
 & = product_l p \( r_l^(upright(c a l)) divides S_(upright(t r u e)) \, bold(theta)_(upright(L C)) \)\
 & quad times product_i p \( r_i^(upright(L C)) divides C_i \, delta \, bold(theta)_(upright(L C)) \)\
 & quad times product_i product_k p \( y_(i k)^(upright(C E)) divides C_i \, S_(upright(t r u e)) \, bold(theta)_(upright(C E)) \) . $

where

$ bold(theta)_(upright(L C)) = \( alpha_(upright(L C)) \, beta_(upright(L C)) \, sigma_(upright(L C)) \) $

and

$ bold(theta)_(upright(C E)) = \( alpha_(upright(C E)) \, beta_(upright(C E)) \, sigma_(upright(C E)) \) . $

The joint posterior distribution is:

$  & p \( bold(theta) \, upright(bold(C)) \, eta \, delta divides upright(bold(r))^(upright(c a l)) \, upright(bold(r))^(upright(L C)) \, upright(bold(y))^(upright(C E)) \)\
 & prop p \( upright(bold(r))^(upright(c a l)) \, upright(bold(r))^(upright(L C)) \, upright(bold(y))^(upright(C E)) divides upright(bold(C)) \, eta \, delta \, bold(theta) \)\
 & quad times p \( upright(bold(C)) \) p \( eta \) p \( delta \)\
 & quad times p \( bold(theta)_(upright(L C)) \) p \( bold(theta)_(upright(C E)) \) . $

The prior distributions describe the initial uncertainty in the plasma concentrations, U+3 stock concentration, relative method bias and calibration parameters. The posterior distribution jointly updates these quantities using information from both analytical procedures.

== Method comparison
<sec-compare>
The multiplicative difference between the two analytical methods is described by

$ R_i = C_(L C \, i) / C_(C E \, i) = exp \( delta \) . $

Thus,

$ R = 1 $

corresponds to identical concentration scales, while values above or below one indicate systematic differences between LC-MS/MS and CE-UV:

$delta = 0$ no relative method bias. $delta > 0$ LC-MS estimates higher concentrations. $delta < 0$ LC-MS estimates lower concentrations.

The corresponding absolute difference for sample $\( i \)$ is

$ Delta_i = C_i^(upright(L C)) - C_i^(upright(C E)) = C_i [exp \( delta \) - 1] . $

Both quantities are derived from the joint posterior distribution. Consequently, their uncertainty reflects the uncertainty in the calibration procedures, stock concentration and plasma concentrations.

For example, $delta = 0.1$ corresponds to approximately 10.5% higher LC-MS concentrations.

= Generative model Assumptions, dependencies, DAG
<generative-model-assumptions-dependencies-dag>
#Skylighting(([#NormalTok("flowchart LR");],
[],
[#NormalTok("    %% Shared sample and stock");],
[#NormalTok("    C((Native uracil<br/>concentration C))");],
[#NormalTok("    U3[U+3 stock solution<br/>shared concentration S]");],
[],
[#NormalTok("    %% LC-MS/MS");],
[#NormalTok("    subgraph LCMS[\"LC-MS/MS — Surrogate analyte\"]");],
[#NormalTok("        direction TB");],
[],
[#NormalTok("        CAL[Calibration solutions<br/>Known U+3 concentrations]");],
[#NormalTok("        IS1[U+6 internal standard<br/>Constant concentration]");],
[#NormalTok("        R_CAL[U+3 / U+6<br/>peak-area ratio]");],
[],
[#NormalTok("        PLASMA1[Plasma aliquot]");],
[#NormalTok("        IS2[U+6 internal standard<br/>Constant concentration]");],
[#NormalTok("        R_UNK[Native U / U+6<br/>peak-area ratio]");],
[],
[#NormalTok("        CAL --> R_CAL");],
[#NormalTok("        IS1 --> R_CAL");],
[],
[#NormalTok("        PLASMA1 --> R_UNK");],
[#NormalTok("        IS2 --> R_UNK");],
[#NormalTok("    end");],
[],
[#NormalTok("    %% CE-UV");],
[#NormalTok("    subgraph CE[\"CE-UV — Standard addition\"]");],
[#NormalTok("        direction TB");],
[],
[#NormalTok("        PLASMA2[Plasma aliquot]");],
[#NormalTok("        ADD[U+3 standard additions<br/>Known added volumes]");],
[#NormalTok("        DIL[Final concentrations<br/>Including dilution]");],
[#NormalTok("        RESP[UV response]");],
[],
[#NormalTok("        PLASMA2 --> DIL");],
[#NormalTok("        ADD --> DIL");],
[#NormalTok("        DIL --> RESP");],
[#NormalTok("    end");],
[],
[#NormalTok("    %% Shared dependencies");],
[#NormalTok("    C --> PLASMA1");],
[#NormalTok("    C --> PLASMA2");],
[],
[#NormalTok("    U3 --> CAL");],
[#NormalTok("    U3 --> ADD");],
[],
[#NormalTok("    %% Concentration inference");],
[#NormalTok("    R_CAL --> LC_EST((LC-MS/MS<br/>concentration))");],
[#NormalTok("    R_UNK --> LC_EST");],
[],
[#NormalTok("    RESP --> CE_EST((CE-UV<br/>concentration))");],
[],
[#NormalTok("    LC_EST --> DIFF[Method comparison<br/>Posterior difference]");],
[#NormalTok("    CE_EST --> DIFF");],
[],
[#NormalTok("    %% Styling");],
[#NormalTok("    style C fill:#bbf,stroke:#333,stroke-width:2px,stroke-dasharray:5 5");],
[#NormalTok("    style U3 fill:#f55,stroke:#333,stroke-width:2px");],
[#NormalTok("    style LC_EST fill:#9f9,stroke:#333,stroke-width:2px");],
[#NormalTok("    style CE_EST fill:#9f9,stroke:#333,stroke-width:2px");],
[#NormalTok("    style DIFF fill:#bbf,stroke:#333,stroke-width:2px");],));
#block[

#block[
#box(image("index_files\\figure-typst\\mermaid-figure-2.png", height: 3.51in, width: 6.5in))

]

]
= Stan implementation Stan code and explanation
<stan-implementation-stan-code-and-explanation>
#block[
#callout(
body: 
[
#Skylighting(([],
[#KeywordTok("data");#NormalTok(" {");],
[#NormalTok("  ");#DataTypeTok("int");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("1");#NormalTok("> N_sample;");],
[],
[#NormalTok("  ");#CommentTok("// LC-MS calibration");],
[#NormalTok("  ");#DataTypeTok("int");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("2");#NormalTok("> N_cal;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok(">[N_cal] x_cal_nom;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_cal] y_cal;");],
[],
[#NormalTok("  ");#CommentTok("// LC-MS unknown samples");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] y_unk;");],
[],
[#NormalTok("  ");#CommentTok("// CE standard addition");],
[#NormalTok("  ");#DataTypeTok("int");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("1");#NormalTok("> N_sa;");],
[#NormalTok("  ");#DataTypeTok("array");#NormalTok("[N_sa] ");#DataTypeTok("int");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("1");#NormalTok(", ");#KeywordTok("upper");#NormalTok("=N_sample> sample_id;");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok("> s_nom;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok(">[N_sa] v;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sa] y_sa;");],
[],
[#NormalTok("  ");#CommentTok("// Initial sample volumes");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok(">[N_sample] V0;");],
[],
[#NormalTok("  ");#CommentTok("// Relative uncertainty of U+3 stock");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok("> stock_rel_sd;");],
[#NormalTok("}");],
[],
[#KeywordTok("parameters");#NormalTok(" {");],
[#NormalTok("  ");#CommentTok("// Shared U+3 stock concentration");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok(" log_stock_scale;");],
[],
[#NormalTok("  ");#CommentTok("// Plasma concentrations (CE reference scale)");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] log_C;");],
[],
[#NormalTok("  ");#CommentTok("// Relative LC-MS bias");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok(" delta;");],
[],
[#NormalTok("  ");#CommentTok("// LC-MS calibration");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok(" a_lcms;");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok("> b_lcms;");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok("> sigma_lcms;");],
[],
[#NormalTok("  ");#CommentTok("// CE calibration");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok(" a_ce;");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok("> b_ce;");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok("<");#KeywordTok("lower");#NormalTok("=");#DecValTok("0");#NormalTok("> sigma_ce;");],
[#NormalTok("}");],
[],
[#KeywordTok("transformed parameters");#NormalTok(" {");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok(" stock_scale;");],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok(" S_true;");],
[],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] C;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] C_lcms;");],
[],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_cal] x_cal;");],
[],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sa] c_total;");],
[],
[#NormalTok("  stock_scale = exp(log_stock_scale);");],
[#NormalTok("  S_true = s_nom * stock_scale;");],
[],
[#NormalTok("  C = exp(log_C);");],
[],
[#NormalTok("  ");#CommentTok("// LC-MS method-specific concentrations");],
[#NormalTok("  C_lcms = C * exp(delta);");],
[],
[#NormalTok("  ");#CommentTok("// Actual U+3 calibration concentrations");],
[#NormalTok("  x_cal = x_cal_nom * stock_scale;");],
[],
[#NormalTok("  ");#CommentTok("// CE standard-addition concentrations");],
[#NormalTok("  ");#ControlFlowTok("for");#NormalTok(" (j ");#ControlFlowTok("in");#NormalTok(" ");#DecValTok("1");#NormalTok(":N_sa) {");],
[#NormalTok("    ");#DataTypeTok("int");#NormalTok(" i = sample_id[j];");],
[],
[#NormalTok("    c_total[j] =");],
[#NormalTok("      (C[i] * V0[i] + S_true * v[j]) /");],
[#NormalTok("      (V0[i] + v[j]);");],
[#NormalTok("  }");],
[#NormalTok("}");],
[],
[#KeywordTok("model");#NormalTok(" {");],
[#NormalTok("  ");#CommentTok("// -----------------------------------------------");],
[#NormalTok("  ");#CommentTok("// Priors");],
[#NormalTok("  ");#CommentTok("// -----------------------------------------------");],
[],
[#NormalTok("  log_stock_scale ~ normal(");#DecValTok("0");#NormalTok(", stock_rel_sd);");],
[],
[#NormalTok("  log_C ~ normal(log(");#DecValTok("2");#NormalTok("), ");#DecValTok("1");#NormalTok(");");],
[],
[#NormalTok("  delta ~ normal(");#DecValTok("0");#NormalTok(", ");#FloatTok("0.2");#NormalTok(");");],
[],
[#NormalTok("  ");#CommentTok("// Calibration parameters");],
[#NormalTok("  a_lcms ~ normal(");#DecValTok("0");#NormalTok(", ");#DecValTok("1");#NormalTok(");");],
[#NormalTok("  b_lcms ~ lognormal(log(");#DecValTok("1");#NormalTok("), ");#DecValTok("1");#NormalTok(");");],
[#NormalTok("  sigma_lcms ~ exponential(");#DecValTok("10");#NormalTok(");");],
[],
[#NormalTok("  a_ce ~ normal(");#DecValTok("0");#NormalTok(", ");#DecValTok("1");#NormalTok(");");],
[#NormalTok("  b_ce ~ lognormal(log(");#FloatTok("0.1");#NormalTok("), ");#DecValTok("1");#NormalTok(");");],
[#NormalTok("  sigma_ce ~ exponential(");#DecValTok("10");#NormalTok(");");],
[],
[#NormalTok("  ");#CommentTok("// -----------------------------------------------");],
[#NormalTok("  ");#CommentTok("// LC-MS likelihood");],
[#NormalTok("  ");#CommentTok("// -----------------------------------------------");],
[],
[#NormalTok("  ");#CommentTok("// U+3/U+6 calibration");],
[#NormalTok("  y_cal ~ normal(");],
[#NormalTok("    a_lcms + b_lcms * x_cal,");],
[#NormalTok("    sigma_lcms");],
[#NormalTok("  );");],
[],
[#NormalTok("  ");#CommentTok("// Native U/U+6 unknown samples");],
[#NormalTok("  y_unk ~ normal(");],
[#NormalTok("    a_lcms + b_lcms * C_lcms,");],
[#NormalTok("    sigma_lcms");],
[#NormalTok("  );");],
[],
[#NormalTok("  ");#CommentTok("// -----------------------------------------------");],
[#NormalTok("  ");#CommentTok("// CE standard-addition likelihood");],
[#NormalTok("  ");#CommentTok("// -----------------------------------------------");],
[],
[#NormalTok("  y_sa ~ normal(");],
[#NormalTok("    a_ce + b_ce * c_total,");],
[#NormalTok("    sigma_ce");],
[#NormalTok("  );");],
[#NormalTok("}");],
[],
[#KeywordTok("generated quantities");#NormalTok(" {");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] C_ce;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] delta_C;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] ratio_C;");],
[#NormalTok("  ");#DataTypeTok("vector");#NormalTok("[N_sample] relative_difference;");],
[],
[#NormalTok("  ");#DataTypeTok("real");#NormalTok(" geometric_bias;");],
[],
[#NormalTok("  C_ce = C;");],
[],
[#NormalTok("  geometric_bias = exp(delta);");],
[],
[#NormalTok("  ");#ControlFlowTok("for");#NormalTok(" (i ");#ControlFlowTok("in");#NormalTok(" ");#DecValTok("1");#NormalTok(":N_sample) {");],
[#NormalTok("    delta_C[i] = C_lcms[i] - C_ce[i];");],
[],
[#NormalTok("    ratio_C[i] = C_lcms[i] / C_ce[i];");],
[],
[#NormalTok("    relative_difference[i] =");],
[#NormalTok("      ");#DecValTok("2");#NormalTok(" * (C_lcms[i] - C_ce[i]) /");],
[#NormalTok("      (C_lcms[i] + C_ce[i]);");],
[#NormalTok("  }");],
[#NormalTok("}");],));
]
, 
title: 
[
Stan code - click to display
]
, 
background_color: 
rgb("#dae6fb")
, 
icon_color: 
rgb("#0758E5")
, 
icon: 
none
, 
body_background_color: 
white
)
]
= Data
<data>
#Skylighting(([#NormalTok("simdata_lcms ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("gt");#NormalTok("()");],));
#{set text(font: ("system-ui", "Segoe UI", "Roboto", "Helvetica", "Arial", "sans-serif", "Apple Color Emoji", "Segoe UI Emoji", "Segoe UI Symbol", "Noto Color Emoji") , size: 12pt); table(
  columns: 4,
  align: (left,right,right,right,),
  table.header(table.cell(align: bottom + left, fill: rgb("#ffffff"))[#set text(size: 1.0em , weight: "regular" , fill: rgb("#333333")); sample\_type], table.cell(align: bottom + right, fill: rgb("#ffffff"))[#set text(size: 1.0em , weight: "regular" , fill: rgb("#333333")); sample\_id], table.cell(align: bottom + right, fill: rgb("#ffffff"))[#set text(size: 1.0em , weight: "regular" , fill: rgb("#333333")); x\_true], table.cell(align: bottom + right, fill: rgb("#ffffff"))[#set text(size: 1.0em , weight: "regular" , fill: rgb("#333333")); y\_obs],),
  table.hline(),
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.0000000], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[-0.009647922],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.2502646], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.178658993],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.5005291], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.421352991],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.7507937], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.597774383],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[5], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.0010582], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.792976511],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2.0021164], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.649453825],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[7], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.0042329], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3.202635757],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.0063493], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.798423234],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[9], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.0084658], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.411270610],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[10], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[10.0105822], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[7.984939420],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[11], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.0000000], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.007354540],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[12], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.2502646], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.198769197],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[13], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.5005291], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.407451166],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[14], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.7507937], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.585899375],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[15], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.0010582], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.785501821],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[16], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2.0021164], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.591291938],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[17], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.0042329], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3.191866472],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[18], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.0063493], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.824565223],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[19], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.0084658], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.430459815],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[20], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[10.0105822], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.006112410],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[21], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.0000000], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[-0.005384048],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[22], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.2502646], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.195276062],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[23], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.5005291], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.401461837],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[24], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.7507937], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.602088498],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[25], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.0010582], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.805197095],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[26], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2.0021164], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.590492974],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[27], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.0042329], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3.190682870],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[28], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.0063493], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.823035639],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[29], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.0084658], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.398543221],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[30], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[10.0105822], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.013011475],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[31], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.0000000], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[-0.000854558],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[32], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.2502646], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.185843904],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[33], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.5005291], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.409289218],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[34], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.7507937], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.603231507],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[35], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.0010582], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.821843329],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[36], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2.0021164], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1.603455052],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[37], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.0042329], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3.198413129],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[38], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.0063493], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.809253897],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[39], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.0084658], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.388988757],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[calibration], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[40], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[10.0105822], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[7.995927379],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[1], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.0558887], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.452365038],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8.6590953], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.922279437],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.9841856], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3.986359043],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6.6579270], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[5.324613253],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[5], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3.5878960], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2.860559113],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[6], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[4.9283059], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[3.912364352],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[7], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[9.4528692], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[7.567527881],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[8], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2.8319108], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[2.276953262],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[9], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.7133421], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[0.551342907],
  table.cell(align: horizon + left, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[unknown], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[10], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[9.6871824], table.cell(align: horizon + right, stroke: (top: (paint: rgb("#d3d3d3"), thickness: 0.75pt)))[7.771981953],
)}
#Skylighting(([#NormalTok("simdata_lcms ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("kable");#NormalTok("()");],));
#block[
#table(
  columns: 4,
  align: (left,right,right,right,),
  table.header([sample\_type], [sample\_id], [x\_true], [y\_obs],),
  table.hline(),
  [calibration], [1], [0.0000000], [-0.0096479],
  [calibration], [2], [0.2502646], [0.1786590],
  [calibration], [3], [0.5005291], [0.4213530],
  [calibration], [4], [0.7507937], [0.5977744],
  [calibration], [5], [1.0010582], [0.7929765],
  [calibration], [6], [2.0021164], [1.6494538],
  [calibration], [7], [4.0042329], [3.2026358],
  [calibration], [8], [6.0063493], [4.7984232],
  [calibration], [9], [8.0084658], [6.4112706],
  [calibration], [10], [10.0105822], [7.9849394],
  [calibration], [11], [0.0000000], [0.0073545],
  [calibration], [12], [0.2502646], [0.1987692],
  [calibration], [13], [0.5005291], [0.4074512],
  [calibration], [14], [0.7507937], [0.5858994],
  [calibration], [15], [1.0010582], [0.7855018],
  [calibration], [16], [2.0021164], [1.5912919],
  [calibration], [17], [4.0042329], [3.1918665],
  [calibration], [18], [6.0063493], [4.8245652],
  [calibration], [19], [8.0084658], [6.4304598],
  [calibration], [20], [10.0105822], [8.0061124],
  [calibration], [21], [0.0000000], [-0.0053840],
  [calibration], [22], [0.2502646], [0.1952761],
  [calibration], [23], [0.5005291], [0.4014618],
  [calibration], [24], [0.7507937], [0.6020885],
  [calibration], [25], [1.0010582], [0.8051971],
  [calibration], [26], [2.0021164], [1.5904930],
  [calibration], [27], [4.0042329], [3.1906829],
  [calibration], [28], [6.0063493], [4.8230356],
  [calibration], [29], [8.0084658], [6.3985432],
  [calibration], [30], [10.0105822], [8.0130115],
  [calibration], [31], [0.0000000], [-0.0008546],
  [calibration], [32], [0.2502646], [0.1858439],
  [calibration], [33], [0.5005291], [0.4092892],
  [calibration], [34], [0.7507937], [0.6032315],
  [calibration], [35], [1.0010582], [0.8218433],
  [calibration], [36], [2.0021164], [1.6034551],
  [calibration], [37], [4.0042329], [3.1984131],
  [calibration], [38], [6.0063493], [4.8092539],
  [calibration], [39], [8.0084658], [6.3889888],
  [calibration], [40], [10.0105822], [7.9959274],
  [unknown], [1], [8.0558887], [6.4523650],
  [unknown], [2], [8.6590953], [6.9222794],
  [unknown], [3], [4.9841856], [3.9863590],
  [unknown], [4], [6.6579270], [5.3246133],
  [unknown], [5], [3.5878960], [2.8605591],
  [unknown], [6], [4.9283059], [3.9123644],
  [unknown], [7], [9.4528692], [7.5675279],
  [unknown], [8], [2.8319108], [2.2769533],
  [unknown], [9], [0.7133421], [0.5513429],
  [unknown], [10], [9.6871824], [7.7719820],
)
]
= Posterior
<posterior>
#Skylighting(([#NormalTok("method_conc_plot ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(lcms)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_histogram");#NormalTok("(");#AttributeTok("bins =");#NormalTok(" ");#DecValTok("30");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("facet_wrap");#NormalTok("(");#SpecialCharTok("~");#NormalTok(" index, ");#AttributeTok("scale =");#NormalTok(" ");#StringTok("\"free\"");#NormalTok(")");],));
#box(image("index_files/figure-typst/unnamed-chunk-4-1.svg"))

#Skylighting(([#NormalTok("draws ");#SpecialCharTok("%>%");#NormalTok(" ");#FunctionTok("select");#NormalTok("(");#FunctionTok("starts_with");#NormalTok("(");#StringTok("\"ratio\"");#NormalTok(")) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("draw =");#NormalTok(" ");#DecValTok("1");#SpecialCharTok(":");#FunctionTok("n");#NormalTok("()) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("pivot_longer");#NormalTok("(");#SpecialCharTok("-");#NormalTok("draw) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(value)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_histogram");#NormalTok("(");#AttributeTok("bins =");#NormalTok(" ");#DecValTok("100");#NormalTok(")");],));
#box(image("index_files/figure-typst/unnamed-chunk-5-1.svg"))

#Skylighting(([#NormalTok("draws ");#SpecialCharTok("%>%");#NormalTok(" ");#FunctionTok("select");#NormalTok("(");#FunctionTok("contains");#NormalTok("(");#StringTok("\"difference\"");#NormalTok(")) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("draw =");#NormalTok(" ");#DecValTok("1");#SpecialCharTok(":");#FunctionTok("n");#NormalTok("()) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("pivot_longer");#NormalTok("(");#SpecialCharTok("-");#NormalTok("draw) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(value)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_histogram");#NormalTok("(");#AttributeTok("bins =");#NormalTok(" ");#DecValTok("100");#NormalTok(")");],));
#block[
#box(image("index_files/figure-typst/unnamed-chunk-5-2.svg"))

]
#Skylighting(([#NormalTok("method_conc_plot ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(lcms, ce)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("stat_density_2d");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("fill =");#NormalTok(" ");#FunctionTok("after_stat");#NormalTok("(ndensity)), ");#AttributeTok("geom =");#NormalTok(" ");#StringTok("\"raster\"");#NormalTok(", ");#AttributeTok("bins =");#NormalTok(" ");#DecValTok("10");#NormalTok(", ");#AttributeTok("contour =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_point");#NormalTok("() ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_abline");#NormalTok("(");#AttributeTok("lty =");#NormalTok(" ");#DecValTok("2");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("coord_fixed");#NormalTok("()");],));
#block[
#box(image("index_files/figure-typst/unnamed-chunk-5-3.svg"))

]
#Skylighting(([#NormalTok("method_conc_plot ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(lcms, ce)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_point");#NormalTok("() ");#SpecialCharTok("+");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("facet_wrap");#NormalTok("(");#SpecialCharTok("~");#NormalTok(" index)");],));
#block[
#box(image("index_files/figure-typst/unnamed-chunk-5-4.svg"))

]
#Skylighting(([#NormalTok("method_conc_plot ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("avg =");#NormalTok(" ");#FunctionTok("rowMeans");#NormalTok("(");#FunctionTok("pick");#NormalTok("(lcms, ce), ");#AttributeTok("na.rm =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok("),");],
[#NormalTok("         ");#AttributeTok("diff =");#NormalTok(" (lcms ");#SpecialCharTok("-");#NormalTok(" ce)");#SpecialCharTok("/");#NormalTok("avg,");],
[#NormalTok("         ");#AttributeTok("avg_grand =");#NormalTok(" ");#FunctionTok("mean");#NormalTok("(diff),");],
[#NormalTok("         ");#AttributeTok("avg_se =");#NormalTok(" ");#FunctionTok("sd");#NormalTok("(diff),");],
[#NormalTok("         ");#AttributeTok("avg_high =");#NormalTok(" avg_grand ");#SpecialCharTok("+");#NormalTok(" ");#FloatTok("1.96");#NormalTok(" ");#SpecialCharTok("*");#NormalTok(" avg_se,");],
[#NormalTok("         ");#AttributeTok("avg_low =");#NormalTok(" avg_grand ");#SpecialCharTok("-");#NormalTok(" ");#FloatTok("1.96");#NormalTok(" ");#SpecialCharTok("*");#NormalTok(" avg_se) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(avg, diff)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_point");#NormalTok("() ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_abline");#NormalTok("(");#AttributeTok("intercept =");#NormalTok(" ");#DecValTok("0");#NormalTok(", ");#AttributeTok("slope =");#NormalTok(" ");#DecValTok("0");#NormalTok(", ");#AttributeTok("lty =");#NormalTok(" ");#DecValTok("3");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_hline");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("yintercept =");#NormalTok(" avg_grand), ");#AttributeTok("lty =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");#AttributeTok("linewidth =");#NormalTok(" ");#DecValTok("1");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_hline");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("yintercept =");#NormalTok(" avg_high), ");#AttributeTok("lty =");#NormalTok(" ");#DecValTok("4");#NormalTok(", ");#AttributeTok("linewidth =");#NormalTok(" ");#FloatTok("1.5");#NormalTok(", ");#AttributeTok("color =");#NormalTok(" ");#StringTok("\"lightgreen\"");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_hline");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("yintercept =");#NormalTok(" avg_low), ");#AttributeTok("lty =");#NormalTok(" ");#DecValTok("4");#NormalTok(", ");#AttributeTok("linewidth =");#NormalTok(" ");#FloatTok("1.5");#NormalTok(", ");#AttributeTok("color =");#NormalTok(" ");#StringTok("\"lightgreen\"");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("labs");#NormalTok("(");#AttributeTok("y =");#NormalTok(" ");#StringTok("\"Relative difference\"");#NormalTok(",");],
[#NormalTok("       ");#AttributeTok("x =");#NormalTok(" ");#StringTok("\"Mean\"");#NormalTok(")");],));
#block[
#box(image("index_files/figure-typst/unnamed-chunk-5-5.svg"))

]
= Surrogate analyte calibration curve
<surrogate-analyte-calibration-curve>
#Skylighting(([#NormalTok("cal_data ");#OtherTok("<-");#NormalTok(" simdata_lcms ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(sample_type ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"calibration\"");#NormalTok(")");],
[],
[#NormalTok("draws_plot ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#FunctionTok("matches");#NormalTok("(");#StringTok("\"^a_lc|^b_lc\"");#NormalTok(")) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("draw =");#NormalTok(" ");#FunctionTok("row_number");#NormalTok("()) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("expand_grid");#NormalTok("(");#AttributeTok("x_conc =");#NormalTok(" cal_data ");#SpecialCharTok("%>%");#NormalTok(" ");#FunctionTok("pull");#NormalTok("(x_true)) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("y_cal_rep =");#NormalTok(" a_lcms ");#SpecialCharTok("+");#NormalTok(" b_lcms ");#SpecialCharTok("*");#NormalTok(" x_conc) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(x_conc, y_cal_rep)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_line");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("group =");#NormalTok(" draw), ");#AttributeTok("alpha =");#NormalTok(" ");#FloatTok("0.4");#NormalTok(", ");#AttributeTok("color =");#NormalTok(" ");#StringTok("\"skyblue\"");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_point");#NormalTok("(");#FunctionTok("aes");#NormalTok("(x_true, y_obs), ");#AttributeTok("data =");#NormalTok(" cal_data)");],));
#box(image("index_files/figure-typst/unnamed-chunk-6-1.svg"))

= Standard addition curves
<standard-addition-curves>
#Skylighting(([#NormalTok("sa_rep_data ");#OtherTok("<-");#NormalTok(" draws_plot ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#FunctionTok("matches");#NormalTok("(");#StringTok("\"^a_ce|^b_ce|^C_ce\"");#NormalTok(")) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("draw =");#NormalTok(" ");#FunctionTok("row_number");#NormalTok("()) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("pivot_longer");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("cols =");#NormalTok(" ");#FunctionTok("matches");#NormalTok("(");#StringTok("\"^C_ce\"");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("names_to =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\".value\"");#NormalTok(", ");#StringTok("\"sample_id\"");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("names_pattern =");#NormalTok(" ");#StringTok("\"(C_ce)");#SpecialCharTok("\\\\");#StringTok("[(");#SpecialCharTok("\\\\");#StringTok("d+)");#SpecialCharTok("\\\\");#StringTok("]\"");],
[#NormalTok("  ) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("sample_id =");#NormalTok(" ");#FunctionTok("as.integer");#NormalTok("(sample_id)) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("inner_join");#NormalTok("(");],
[#NormalTok("    simdata_ceuv ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("      ");#FunctionTok("distinct");#NormalTok("(sample_id, addition, V0, v, s, c_added, y_sa),");],
[#NormalTok("    ");#AttributeTok("by =");#NormalTok(" ");#StringTok("\"sample_id\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("relationship =");#NormalTok(" ");#StringTok("\"many-to-many\"");],
[#NormalTok("  ) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("c_native =");#NormalTok(" C_ce ");#SpecialCharTok("*");#NormalTok(" V0 ");#SpecialCharTok("/");#NormalTok(" (V0 ");#SpecialCharTok("+");#NormalTok(" v),");],
[#NormalTok("    ");#AttributeTok("c_total =");#NormalTok(" c_native ");#SpecialCharTok("+");#NormalTok(" c_added,");],
[#NormalTok("    ");#AttributeTok("y_rep =");#NormalTok(" a_ce ");#SpecialCharTok("+");#NormalTok(" b_ce ");#SpecialCharTok("*");#NormalTok(" c_total");],
[#NormalTok("  )");],
[],
[#NormalTok("sa_rep_data ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(c_added, y_sa)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_line");#NormalTok("(");],
[#NormalTok("    ");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" c_added, ");#AttributeTok("y =");#NormalTok(" y_rep, ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("paste");#NormalTok("(draw, sample_id)),");],
[#NormalTok("    ");#AttributeTok("alpha =");#NormalTok(" ");#FloatTok("0.1");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("color =");#NormalTok(" ");#StringTok("\"skyblue\"");],
[#NormalTok("  ) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_point");#NormalTok("() ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("facet_wrap");#NormalTok("(");#SpecialCharTok("~");#NormalTok(" sample_id) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_vline");#NormalTok("(");#AttributeTok("xintercept =");#NormalTok(" ");#DecValTok("0");#NormalTok(")");],));
#box(image("index_files/figure-typst/unnamed-chunk-7-1.svg"))

= Prior
<prior>
== Prior predictive checks
<prior-predictive-checks>
#block[
#Skylighting(([#NormalTok("yrep_prior ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as_draws_matrix");#NormalTok("(fit_prior");#SpecialCharTok("$");#FunctionTok("draws");#NormalTok("(");#StringTok("\"y_rep\"");#NormalTok("))");],
[],
[#NormalTok("bayesplot");#SpecialCharTok("::");#FunctionTok("ppc_dens_overlay");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("y =");#NormalTok(" stan_data");#SpecialCharTok("$");#NormalTok("y,");],
[#NormalTok("  ");#AttributeTok("yrep =");#NormalTok(" yrep_prior[");],
[#NormalTok("    ");#FunctionTok("seq_len");#NormalTok("(");#FunctionTok("min");#NormalTok("(");#DecValTok("50");#NormalTok(", ");#FunctionTok("nrow");#NormalTok("(yrep_prior))),");],
[#NormalTok("    ,");],
[#NormalTok("    ");#AttributeTok("drop =");#NormalTok(" ");#ConstantTok("FALSE");],
[#NormalTok("  ]");],
[#NormalTok(")");],));
]
= Data
<data-1>
== Simulated data
<simulated-data>
#block[
#Skylighting(([#FunctionTok("tibble");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("quantity =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"Observations\"");#NormalTok(", ");#StringTok("\"Predictor range\"");#NormalTok(", ");#StringTok("\"Outcome range\"");#NormalTok("),");],
[#NormalTok("  ");#AttributeTok("value =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");],
[#NormalTok("    stan_data");#SpecialCharTok("$");#NormalTok("N,");],
[#NormalTok("    ");#FunctionTok("paste");#NormalTok("(");#FunctionTok("range");#NormalTok("(stan_data");#SpecialCharTok("$");#NormalTok("x), ");#AttributeTok("collapse =");#NormalTok(" ");#StringTok("\" to \"");#NormalTok("),");],
[#NormalTok("    ");#FunctionTok("paste");#NormalTok("(");#FunctionTok("range");#NormalTok("(stan_data");#SpecialCharTok("$");#NormalTok("y), ");#AttributeTok("collapse =");#NormalTok(" ");#StringTok("\" to \"");#NormalTok(")");],
[#NormalTok("  )");],
[#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  knitr");#SpecialCharTok("::");#FunctionTok("kable");#NormalTok("()");],));
]
== Experimental data
<experimental-data>
#block[
#Skylighting(([#FunctionTok("tibble");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("quantity =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"Observations\"");#NormalTok(", ");#StringTok("\"Predictor range\"");#NormalTok(", ");#StringTok("\"Outcome range\"");#NormalTok("),");],
[#NormalTok("  ");#AttributeTok("value =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");],
[#NormalTok("    stan_data");#SpecialCharTok("$");#NormalTok("N,");],
[#NormalTok("    ");#FunctionTok("paste");#NormalTok("(");#FunctionTok("range");#NormalTok("(stan_data");#SpecialCharTok("$");#NormalTok("x), ");#AttributeTok("collapse =");#NormalTok(" ");#StringTok("\" to \"");#NormalTok("),");],
[#NormalTok("    ");#FunctionTok("paste");#NormalTok("(");#FunctionTok("range");#NormalTok("(stan_data");#SpecialCharTok("$");#NormalTok("y), ");#AttributeTok("collapse =");#NormalTok(" ");#StringTok("\" to \"");#NormalTok(")");],
[#NormalTok("  )");],
[#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  knitr");#SpecialCharTok("::");#FunctionTok("kable");#NormalTok("()");],));
]
= Computational diagnostics R-hat, ESS, divergences, BFMI
<computational-diagnostics-r-hat-ess-divergences-bfmi>
== Sampler diagnostics
<sampler-diagnostics>
#block[
#Skylighting(([#NormalTok("fit");#SpecialCharTok("$");#FunctionTok("diagnostic_summary");#NormalTok("()");],));
#block[
#Skylighting(([#NormalTok("$num_divergent");],
[#NormalTok("[1] 0 0 0 0");],
[],
[#NormalTok("$num_max_treedepth");],
[#NormalTok("[1] 0 0 0 0");],
[],
[#NormalTok("$ebfmi");],
[#NormalTok("[1] 0.8367231 0.8752675 0.8965676 0.8495495");],));
]
]
= Posterior
<posterior-1>
== Posterior predictive checks Does the model reproduce relevant features?
<posterior-predictive-checks-does-the-model-reproduce-relevant-features>
#block[
#Skylighting(([#NormalTok("yrep_post ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as_draws_matrix");#NormalTok("(fit");#SpecialCharTok("$");#FunctionTok("draws");#NormalTok("(");#StringTok("\"y_rep\"");#NormalTok("))");],
[],
[#NormalTok("bayesplot");#SpecialCharTok("::");#FunctionTok("ppc_dens_overlay");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("y =");#NormalTok(" stan_data");#SpecialCharTok("$");#NormalTok("y,");],
[#NormalTok("  ");#AttributeTok("yrep =");#NormalTok(" yrep_post[");],
[#NormalTok("    ");#FunctionTok("seq_len");#NormalTok("(");#FunctionTok("min");#NormalTok("(");#DecValTok("50");#NormalTok(", ");#FunctionTok("nrow");#NormalTok("(yrep_post))),");],
[#NormalTok("    ,");],
[#NormalTok("    ");#AttributeTok("drop =");#NormalTok(" ");#ConstantTok("FALSE");],
[#NormalTok("  ]");],
[#NormalTok(")");],));
]
== Parameter summaries
<parameter-summaries>
#Skylighting(([#NormalTok("fit");#SpecialCharTok("$");#FunctionTok("summary");#NormalTok("() ");#SpecialCharTok("|>");],
[#NormalTok("  knitr");#SpecialCharTok("::");#FunctionTok("kable");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],));
#table(
  columns: (25.81%, 8.6%, 8.6%, 6.45%, 6.45%, 8.6%, 8.6%, 6.45%, 10.75%, 9.68%),
  align: (left,right,right,right,right,right,right,right,right,right,),
  table.header([variable], [mean], [median], [sd], [mad], [q5], [q95], [rhat], [ess\_bulk], [ess\_tail],),
  table.hline(),
  [lp\_\_], [423.825], [424.152], [3.434], [3.364], [417.649], [428.777], [1.000], [2202.743], [4257.230],
  [log\_stock\_scale], [0.000], [0.000], [0.001], [0.001], [-0.002], [0.002], [1.001], [9039.249], [5847.276],
  [log\_C\[1\]], [2.078], [2.078], [0.006], [0.006], [2.069], [2.087], [1.001], [1475.228], [2785.997],
  [log\_C\[2\]], [2.147], [2.147], [0.005], [0.005], [2.138], [2.157], [1.002], [1470.371], [2683.936],
  [log\_C\[3\]], [1.596], [1.596], [0.007], [0.006], [1.585], [1.607], [1.002], [1645.576], [3029.475],
  [log\_C\[4\]], [1.887], [1.887], [0.006], [0.006], [1.878], [1.897], [1.002], [1550.358], [2849.787],
  [log\_C\[5\]], [1.264], [1.264], [0.008], [0.008], [1.252], [1.276], [1.001], [1850.646], [3159.942],
  [log\_C\[6\]], [1.579], [1.579], [0.007], [0.006], [1.568], [1.590], [1.002], [1687.093], [3070.969],
  [log\_C\[7\]], [2.236], [2.236], [0.005], [0.005], [2.227], [2.245], [1.002], [1425.047], [2320.210],
  [log\_C\[8\]], [1.030], [1.030], [0.009], [0.009], [1.015], [1.044], [1.002], [2222.939], [3839.699],
  [log\_C\[9\]], [-0.380], [-0.380], [0.028], [0.027], [-0.427], [-0.335], [1.000], [3256.033], [4222.763],
  [log\_C\[10\]], [2.263], [2.263], [0.005], [0.005], [2.254], [2.272], [1.002], [1428.655], [2656.162],
  [delta], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [a\_lcms], [0.000], [0.000], [0.003], [0.003], [-0.005], [0.006], [1.000], [6703.131], [5153.267],
  [b\_lcms], [0.801], [0.801], [0.001], [0.001], [0.799], [0.802], [1.001], [9257.316], [5885.070],
  [sigma\_lcms], [0.015], [0.015], [0.002], [0.002], [0.012], [0.018], [1.001], [3704.108], [4774.835],
  [a\_ce], [0.006], [0.006], [0.005], [0.005], [-0.003], [0.014], [1.002], [2240.734], [3617.690],
  [b\_ce], [0.150], [0.150], [0.000], [0.000], [0.150], [0.151], [1.000], [5047.587], [5369.754],
  [sigma\_ce], [0.016], [0.016], [0.001], [0.001], [0.014], [0.019], [1.001], [4590.595], [4692.318],
  [stock\_scale], [1.000], [1.000], [0.001], [0.001], [0.998], [1.002], [1.001], [9039.291], [5847.276],
  [S\_true], [99.999], [100.000], [0.099], [0.099], [99.838], [100.162], [1.001], [9039.291], [5847.276],
  [C\[1\]], [7.989], [7.989], [0.045], [0.044], [7.917], [8.063], [1.001], [1475.228], [2785.997],
  [C\[2\]], [8.562], [8.562], [0.047], [0.047], [8.486], [8.641], [1.002], [1470.386], [2683.936],
  [C\[3\]], [4.932], [4.932], [0.032], [0.032], [4.880], [4.986], [1.002], [1645.575], [3029.475],
  [C\[4\]], [6.602], [6.602], [0.039], [0.038], [6.538], [6.667], [1.002], [1550.358], [2849.787],
  [C\[5\]], [3.540], [3.539], [0.027], [0.027], [3.496], [3.584], [1.001], [1850.644], [3159.942],
  [C\[6\]], [4.849], [4.849], [0.032], [0.031], [4.798], [4.901], [1.002], [1687.091], [3070.969],
  [C\[7\]], [9.357], [9.356], [0.050], [0.050], [9.276], [9.439], [1.002], [1425.049], [2320.210],
  [C\[8\]], [2.800], [2.800], [0.025], [0.024], [2.760], [2.841], [1.002], [2222.937], [3839.699],
  [C\[9\]], [0.684], [0.684], [0.019], [0.019], [0.652], [0.715], [1.000], [3256.033], [4222.763],
  [C\[10\]], [9.610], [9.610], [0.052], [0.051], [9.527], [9.695], [1.002], [1428.667], [2656.162],
  [C\_lcms\[1\]], [8.065], [8.065], [0.020], [0.019], [8.033], [8.097], [1.000], [11209.776], [6418.274],
  [C\_lcms\[2\]], [8.643], [8.643], [0.020], [0.020], [8.610], [8.677], [1.000], [11931.039], [6770.379],
  [C\_lcms\[3\]], [4.978], [4.979], [0.018], [0.018], [4.948], [5.008], [1.000], [11280.051], [5603.956],
  [C\_lcms\[4\]], [6.665], [6.665], [0.020], [0.020], [6.632], [6.698], [1.000], [11070.067], [5889.441],
  [C\_lcms\[5\]], [3.573], [3.573], [0.018], [0.018], [3.544], [3.602], [1.000], [8293.167], [5544.278],
  [C\_lcms\[6\]], [4.895], [4.895], [0.018], [0.018], [4.865], [4.926], [1.001], [10863.232], [5186.173],
  [C\_lcms\[7\]], [9.445], [9.445], [0.021], [0.020], [9.410], [9.480], [1.001], [10210.467], [6181.938],
  [C\_lcms\[8\]], [2.827], [2.827], [0.018], [0.018], [2.796], [2.856], [1.000], [7535.079], [5738.523],
  [C\_lcms\[9\]], [0.691], [0.691], [0.018], [0.018], [0.661], [0.720], [1.000], [4364.752], [4426.648],
  [C\_lcms\[10\]], [9.701], [9.701], [0.021], [0.020], [9.666], [9.736], [1.000], [9397.038], [6937.687],
  [x\_cal\[1\]], [0.000], [0.000], [0.000], [0.000], [0.000], [0.000], [NA], [NA], [NA],
  [x\_cal\[2\]], [0.250], [0.250], [0.000], [0.000], [0.250], [0.250], [1.001], [9039.302], [5847.276],
  [x\_cal\[3\]], [0.500], [0.500], [0.000], [0.000], [0.499], [0.501], [1.001], [9039.382], [5847.276],
  [x\_cal\[4\]], [0.750], [0.750], [0.001], [0.001], [0.749], [0.751], [1.001], [9039.348], [5847.276],
  [x\_cal\[5\]], [1.000], [1.000], [0.001], [0.001], [0.998], [1.002], [1.001], [9039.291], [5847.276],
  [x\_cal\[6\]], [2.000], [2.000], [0.002], [0.002], [1.997], [2.003], [1.001], [9039.294], [5847.276],
  [x\_cal\[7\]], [4.000], [4.000], [0.004], [0.004], [3.994], [4.006], [1.001], [9039.356], [5847.276],
  [x\_cal\[8\]], [6.000], [6.000], [0.006], [0.006], [5.990], [6.010], [1.001], [9039.270], [5847.276],
  [x\_cal\[9\]], [8.000], [8.000], [0.008], [0.008], [7.987], [8.013], [1.001], [9039.253], [5847.276],
  [x\_cal\[10\]], [10.000], [10.000], [0.010], [0.010], [9.984], [10.016], [1.001], [9039.291], [5847.276],
  [x\_cal\[11\]], [0.000], [0.000], [0.000], [0.000], [0.000], [0.000], [NA], [NA], [NA],
  [x\_cal\[12\]], [0.250], [0.250], [0.000], [0.000], [0.250], [0.250], [1.001], [9039.302], [5847.276],
  [x\_cal\[13\]], [0.500], [0.500], [0.000], [0.000], [0.499], [0.501], [1.001], [9039.382], [5847.276],
  [x\_cal\[14\]], [0.750], [0.750], [0.001], [0.001], [0.749], [0.751], [1.001], [9039.348], [5847.276],
  [x\_cal\[15\]], [1.000], [1.000], [0.001], [0.001], [0.998], [1.002], [1.001], [9039.291], [5847.276],
  [x\_cal\[16\]], [2.000], [2.000], [0.002], [0.002], [1.997], [2.003], [1.001], [9039.294], [5847.276],
  [x\_cal\[17\]], [4.000], [4.000], [0.004], [0.004], [3.994], [4.006], [1.001], [9039.356], [5847.276],
  [x\_cal\[18\]], [6.000], [6.000], [0.006], [0.006], [5.990], [6.010], [1.001], [9039.270], [5847.276],
  [x\_cal\[19\]], [8.000], [8.000], [0.008], [0.008], [7.987], [8.013], [1.001], [9039.253], [5847.276],
  [x\_cal\[20\]], [10.000], [10.000], [0.010], [0.010], [9.984], [10.016], [1.001], [9039.291], [5847.276],
  [x\_cal\[21\]], [0.000], [0.000], [0.000], [0.000], [0.000], [0.000], [NA], [NA], [NA],
  [x\_cal\[22\]], [0.250], [0.250], [0.000], [0.000], [0.250], [0.250], [1.001], [9039.302], [5847.276],
  [x\_cal\[23\]], [0.500], [0.500], [0.000], [0.000], [0.499], [0.501], [1.001], [9039.382], [5847.276],
  [x\_cal\[24\]], [0.750], [0.750], [0.001], [0.001], [0.749], [0.751], [1.001], [9039.348], [5847.276],
  [x\_cal\[25\]], [1.000], [1.000], [0.001], [0.001], [0.998], [1.002], [1.001], [9039.291], [5847.276],
  [x\_cal\[26\]], [2.000], [2.000], [0.002], [0.002], [1.997], [2.003], [1.001], [9039.294], [5847.276],
  [x\_cal\[27\]], [4.000], [4.000], [0.004], [0.004], [3.994], [4.006], [1.001], [9039.356], [5847.276],
  [x\_cal\[28\]], [6.000], [6.000], [0.006], [0.006], [5.990], [6.010], [1.001], [9039.270], [5847.276],
  [x\_cal\[29\]], [8.000], [8.000], [0.008], [0.008], [7.987], [8.013], [1.001], [9039.253], [5847.276],
  [x\_cal\[30\]], [10.000], [10.000], [0.010], [0.010], [9.984], [10.016], [1.001], [9039.291], [5847.276],
  [x\_cal\[31\]], [0.000], [0.000], [0.000], [0.000], [0.000], [0.000], [NA], [NA], [NA],
  [x\_cal\[32\]], [0.250], [0.250], [0.000], [0.000], [0.250], [0.250], [1.001], [9039.302], [5847.276],
  [x\_cal\[33\]], [0.500], [0.500], [0.000], [0.000], [0.499], [0.501], [1.001], [9039.382], [5847.276],
  [x\_cal\[34\]], [0.750], [0.750], [0.001], [0.001], [0.749], [0.751], [1.001], [9039.348], [5847.276],
  [x\_cal\[35\]], [1.000], [1.000], [0.001], [0.001], [0.998], [1.002], [1.001], [9039.291], [5847.276],
  [x\_cal\[36\]], [2.000], [2.000], [0.002], [0.002], [1.997], [2.003], [1.001], [9039.294], [5847.276],
  [x\_cal\[37\]], [4.000], [4.000], [0.004], [0.004], [3.994], [4.006], [1.001], [9039.356], [5847.276],
  [x\_cal\[38\]], [6.000], [6.000], [0.006], [0.006], [5.990], [6.010], [1.001], [9039.270], [5847.276],
  [x\_cal\[39\]], [8.000], [8.000], [0.008], [0.008], [7.987], [8.013], [1.001], [9039.253], [5847.276],
  [x\_cal\[40\]], [10.000], [10.000], [0.010], [0.010], [9.984], [10.016], [1.001], [9039.291], [5847.276],
  [c\_total\[1\]], [7.989], [7.989], [0.045], [0.044], [7.917], [8.063], [1.001], [1475.228], [2785.997],
  [c\_total\[2\]], [8.447], [8.447], [0.045], [0.044], [8.375], [8.520], [1.001], [1476.043], [2791.182],
  [c\_total\[3\]], [8.900], [8.900], [0.044], [0.044], [8.829], [8.973], [1.001], [1477.027], [2759.325],
  [c\_total\[4\]], [10.233], [10.233], [0.044], [0.043], [10.162], [10.306], [1.001], [1482.177], [2734.426],
  [c\_total\[5\]], [12.371], [12.371], [0.044], [0.043], [12.300], [12.443], [1.001], [1496.566], [2787.196],
  [c\_total\[6\]], [16.354], [16.354], [0.043], [0.043], [16.284], [16.425], [1.001], [1544.479], [2937.211],
  [c\_total\[7\]], [23.324], [23.324], [0.043], [0.043], [23.254], [23.396], [1.001], [1703.687], [3025.038],
  [c\_total\[8\]], [8.562], [8.562], [0.047], [0.047], [8.486], [8.641], [1.002], [1470.386], [2683.936],
  [c\_total\[9\]], [9.017], [9.017], [0.047], [0.047], [8.941], [9.096], [1.002], [1471.272], [2673.895],
  [c\_total\[10\]], [9.468], [9.468], [0.047], [0.047], [9.392], [9.546], [1.002], [1472.455], [2636.563],
  [c\_total\[11\]], [10.792], [10.792], [0.046], [0.046], [10.717], [10.870], [1.002], [1477.335], [2673.618],
  [c\_total\[12\]], [12.916], [12.916], [0.046], [0.045], [12.842], [12.994], [1.001], [1491.469], [2684.184],
  [c\_total\[13\]], [16.875], [16.874], [0.045], [0.044], [16.801], [16.950], [1.001], [1536.320], [2852.390],
  [c\_total\[14\]], [23.802], [23.801], [0.045], [0.044], [23.728], [23.877], [1.001], [1685.691], [3166.320],
  [c\_total\[15\]], [4.932], [4.932], [0.032], [0.032], [4.880], [4.986], [1.002], [1645.575], [3029.475],
  [c\_total\[16\]], [5.405], [5.405], [0.032], [0.032], [5.353], [5.459], [1.002], [1645.028], [3054.404],
  [c\_total\[17\]], [5.873], [5.873], [0.032], [0.032], [5.821], [5.927], [1.002], [1645.134], [3066.172],
  [c\_total\[18\]], [7.251], [7.251], [0.032], [0.032], [7.199], [7.304], [1.002], [1650.447], [3074.568],
  [c\_total\[19\]], [9.459], [9.459], [0.032], [0.032], [9.407], [9.512], [1.002], [1670.166], [3093.313],
  [c\_total\[20\]], [13.574], [13.574], [0.032], [0.032], [13.523], [13.628], [1.001], [1749.570], [3060.604],
  [c\_total\[21\]], [20.776], [20.776], [0.034], [0.034], [20.721], [20.832], [1.001], [2026.121], [3361.741],
  [c\_total\[22\]], [6.602], [6.602], [0.039], [0.038], [6.538], [6.667], [1.002], [1550.358], [2849.787],
  [c\_total\[23\]], [7.067], [7.067], [0.039], [0.038], [7.003], [7.132], [1.002], [1550.515], [2883.348],
  [c\_total\[24\]], [7.527], [7.527], [0.039], [0.038], [7.463], [7.592], [1.002], [1552.123], [2947.446],
  [c\_total\[25\]], [8.880], [8.880], [0.039], [0.038], [8.817], [8.945], [1.002], [1558.109], [2847.404],
  [c\_total\[26\]], [11.050], [11.050], [0.039], [0.038], [10.987], [11.113], [1.002], [1575.233], [2866.589],
  [c\_total\[27\]], [15.093], [15.093], [0.038], [0.038], [15.030], [15.156], [1.001], [1632.285], [3014.213],
  [c\_total\[28\]], [22.168], [22.168], [0.039], [0.038], [22.104], [22.232], [1.001], [1831.391], [3301.251],
  [c\_total\[29\]], [3.540], [3.539], [0.027], [0.027], [3.496], [3.584], [1.001], [1850.644], [3159.942],
  [c\_total\[30\]], [4.019], [4.019], [0.027], [0.027], [3.976], [4.063], [1.001], [1848.378], [3241.136],
  [c\_total\[31\]], [4.495], [4.495], [0.027], [0.027], [4.451], [4.538], [1.001], [1847.500], [3257.564],
  [c\_total\[32\]], [5.892], [5.892], [0.027], [0.027], [5.849], [5.936], [1.001], [1851.548], [3276.082],
  [c\_total\[33\]], [8.133], [8.133], [0.027], [0.026], [8.089], [8.177], [1.001], [1874.244], [3306.006],
  [c\_total\[34\]], [12.309], [12.309], [0.027], [0.027], [12.264], [12.354], [1.001], [1978.748], [3286.846],
  [c\_total\[35\]], [19.616], [19.616], [0.030], [0.030], [19.567], [19.665], [1.001], [2357.544], [3873.708],
  [c\_total\[36\]], [4.849], [4.849], [0.032], [0.031], [4.798], [4.901], [1.002], [1687.091], [3070.969],
  [c\_total\[37\]], [5.322], [5.322], [0.032], [0.031], [5.272], [5.375], [1.002], [1687.376], [3058.690],
  [c\_total\[38\]], [5.791], [5.791], [0.032], [0.031], [5.741], [5.843], [1.002], [1688.130], [3056.257],
  [c\_total\[39\]], [7.170], [7.170], [0.032], [0.031], [7.119], [7.221], [1.002], [1694.980], [3071.144],
  [c\_total\[40\]], [9.380], [9.380], [0.032], [0.031], [9.329], [9.431], [1.002], [1717.516], [3185.507],
  [c\_total\[41\]], [13.499], [13.499], [0.032], [0.031], [13.447], [13.551], [1.001], [1803.675], [3473.622],
  [c\_total\[42\]], [20.707], [20.707], [0.034], [0.033], [20.653], [20.763], [1.001], [2094.730], [3783.621],
  [c\_total\[43\]], [9.357], [9.356], [0.050], [0.050], [9.276], [9.439], [1.002], [1425.049], [2320.210],
  [c\_total\[44\]], [9.808], [9.807], [0.050], [0.050], [9.727], [9.890], [1.002], [1426.241], [2334.867],
  [c\_total\[45\]], [10.254], [10.254], [0.050], [0.050], [10.174], [10.336], [1.002], [1427.826], [2385.483],
  [c\_total\[46\]], [11.567], [11.567], [0.050], [0.049], [11.488], [11.649], [1.002], [1432.381], [2419.349],
  [c\_total\[47\]], [13.673], [13.673], [0.049], [0.049], [13.595], [13.754], [1.002], [1444.553], [2379.482],
  [c\_total\[48\]], [17.597], [17.597], [0.048], [0.048], [17.519], [17.677], [1.002], [1482.362], [2503.984],
  [c\_total\[49\]], [24.464], [24.463], [0.048], [0.048], [24.387], [24.543], [1.001], [1611.015], [2880.427],
  [c\_total\[50\]], [2.800], [2.800], [0.025], [0.024], [2.760], [2.841], [1.002], [2222.937], [3839.699],
  [c\_total\[51\]], [3.284], [3.284], [0.025], [0.024], [3.243], [3.324], [1.002], [2218.764], [3791.887],
  [c\_total\[52\]], [3.762], [3.763], [0.025], [0.024], [3.722], [3.803], [1.002], [2215.570], [3753.727],
  [c\_total\[53\]], [5.171], [5.171], [0.025], [0.024], [5.130], [5.211], [1.002], [2214.672], [3807.786],
  [c\_total\[54\]], [7.429], [7.429], [0.025], [0.024], [7.388], [7.469], [1.002], [2235.890], [3829.838],
  [c\_total\[55\]], [11.636], [11.637], [0.025], [0.025], [11.594], [11.678], [1.002], [2369.901], [3809.161],
  [c\_total\[56\]], [19.000], [19.000], [0.028], [0.028], [18.953], [19.046], [1.001], [2833.312], [4415.257],
  [c\_total\[57\]], [0.684], [0.684], [0.019], [0.019], [0.652], [0.715], [1.000], [3256.033], [4222.763],
  [c\_total\[58\]], [1.178], [1.178], [0.019], [0.019], [1.147], [1.210], [1.000], [3238.237], [4319.294],
  [c\_total\[59\]], [1.667], [1.667], [0.019], [0.019], [1.636], [1.699], [1.000], [3221.481], [4317.769],
  [c\_total\[60\]], [3.106], [3.106], [0.019], [0.019], [3.075], [3.138], [1.000], [3191.441], [4413.016],
  [c\_total\[61\]], [5.413], [5.413], [0.019], [0.019], [5.382], [5.445], [1.000], [3199.811], [4484.625],
  [c\_total\[62\]], [9.713], [9.713], [0.020], [0.020], [9.680], [9.746], [1.000], [3398.582], [5056.168],
  [c\_total\[63\]], [17.237], [17.237], [0.023], [0.023], [17.198], [17.276], [1.000], [4112.201], [5320.920],
  [c\_total\[64\]], [9.610], [9.610], [0.052], [0.051], [9.527], [9.695], [1.002], [1428.667], [2656.162],
  [c\_total\[65\]], [10.060], [10.060], [0.051], [0.051], [9.977], [10.145], [1.002], [1429.463], [2653.593],
  [c\_total\[66\]], [10.505], [10.505], [0.051], [0.051], [10.423], [10.590], [1.002], [1430.408], [2647.881],
  [c\_total\[67\]], [11.815], [11.815], [0.051], [0.051], [11.734], [11.898], [1.002], [1434.133], [2679.408],
  [c\_total\[68\]], [13.915], [13.914], [0.050], [0.050], [13.834], [13.997], [1.002], [1445.657], [2675.799],
  [c\_total\[69\]], [17.828], [17.827], [0.049], [0.049], [17.747], [17.908], [1.002], [1483.309], [2876.895],
  [c\_total\[70\]], [24.675], [24.675], [0.049], [0.048], [24.596], [24.755], [1.001], [1606.963], [3033.283],
  [C\_ce\[1\]], [7.989], [7.989], [0.045], [0.044], [7.917], [8.063], [1.001], [1475.228], [2785.997],
  [C\_ce\[2\]], [8.562], [8.562], [0.047], [0.047], [8.486], [8.641], [1.002], [1470.386], [2683.936],
  [C\_ce\[3\]], [4.932], [4.932], [0.032], [0.032], [4.880], [4.986], [1.002], [1645.575], [3029.475],
  [C\_ce\[4\]], [6.602], [6.602], [0.039], [0.038], [6.538], [6.667], [1.002], [1550.358], [2849.787],
  [C\_ce\[5\]], [3.540], [3.539], [0.027], [0.027], [3.496], [3.584], [1.001], [1850.644], [3159.942],
  [C\_ce\[6\]], [4.849], [4.849], [0.032], [0.031], [4.798], [4.901], [1.002], [1687.091], [3070.969],
  [C\_ce\[7\]], [9.357], [9.356], [0.050], [0.050], [9.276], [9.439], [1.002], [1425.049], [2320.210],
  [C\_ce\[8\]], [2.800], [2.800], [0.025], [0.024], [2.760], [2.841], [1.002], [2222.937], [3839.699],
  [C\_ce\[9\]], [0.684], [0.684], [0.019], [0.019], [0.652], [0.715], [1.000], [3256.033], [4222.763],
  [C\_ce\[10\]], [9.610], [9.610], [0.052], [0.051], [9.527], [9.695], [1.002], [1428.667], [2656.162],
  [delta\_C\[1\]], [0.075], [0.075], [0.042], [0.041], [0.006], [0.143], [1.002], [1380.370], [2448.203],
  [delta\_C\[2\]], [0.081], [0.081], [0.045], [0.044], [0.006], [0.153], [1.002], [1380.187], [2472.423],
  [delta\_C\[3\]], [0.047], [0.047], [0.026], [0.026], [0.004], [0.088], [1.002], [1380.973], [2444.586],
  [delta\_C\[4\]], [0.062], [0.062], [0.035], [0.034], [0.005], [0.118], [1.002], [1380.426], [2448.842],
  [delta\_C\[5\]], [0.033], [0.033], [0.019], [0.018], [0.003], [0.063], [1.002], [1381.402], [2430.895],
  [delta\_C\[6\]], [0.046], [0.046], [0.026], [0.025], [0.004], [0.087], [1.002], [1380.791], [2457.848],
  [delta\_C\[7\]], [0.088], [0.088], [0.049], [0.049], [0.007], [0.168], [1.002], [1380.040], [2476.239],
  [delta\_C\[8\]], [0.026], [0.026], [0.015], [0.015], [0.002], [0.050], [1.002], [1380.918], [2478.339],
  [delta\_C\[9\]], [0.006], [0.006], [0.004], [0.004], [0.001], [0.012], [1.002], [1392.901], [2464.565],
  [delta\_C\[10\]], [0.091], [0.091], [0.051], [0.050], [0.007], [0.172], [1.002], [1380.035], [2458.010],
  [ratio\_C\[1\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[2\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[3\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[4\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[5\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[6\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[7\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[8\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[9\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [ratio\_C\[10\]], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
  [relative\_difference\[1\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[2\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[3\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[4\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[5\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[6\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[7\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[8\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[9\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [relative\_difference\[10\]], [0.009], [0.009], [0.005], [0.005], [0.001], [0.018], [1.002], [1378.461], [2458.687],
  [geometric\_bias], [1.009], [1.009], [0.005], [0.005], [1.001], [1.018], [1.002], [1378.464], [2458.687],
)
== Posterior analysis Parameters, latent variables, predictions
<posterior-analysis-parameters-latent-variables-predictions>
= Model evaluation Limitations, alternative structures, sensitivity
<model-evaluation-limitations-alternative-structures-sensitivity>
= Conclusions What did we learn and what comes next?
<conclusions-what-did-we-learn-and-what-comes-next>
= Provenance
<provenance>
#Skylighting(([#CommentTok("#| label: provenance");],
[],
[#NormalTok("provenance ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("tibble");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("item =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");],
[#NormalTok("    ");#StringTok("\"Date\"");#NormalTok(", ");#StringTok("\"Model SHA-256\"");#NormalTok(", ");#StringTok("\"Data SHA-256\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"CmdStan\"");#NormalTok(", ");#StringTok("\"CmdStanR\"");#NormalTok(", ");#StringTok("\"R\"");],
[#NormalTok("  ),");],
[#NormalTok("  ");#AttributeTok("value =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");],
[#NormalTok("    ");#FunctionTok("as.character");#NormalTok("(metadata");#SpecialCharTok("$");#NormalTok("date),");],
[#NormalTok("    metadata");#SpecialCharTok("$");#NormalTok("model_sha256,");],
[#NormalTok("    metadata");#SpecialCharTok("$");#NormalTok("data_sha256,");],
[#NormalTok("    metadata");#SpecialCharTok("$");#NormalTok("cmdstan_version,");],
[#NormalTok("    metadata");#SpecialCharTok("$");#NormalTok("cmdstanr_version,");],
[#NormalTok("    metadata");#SpecialCharTok("$");#NormalTok("R_version");],
[#NormalTok("  )");],
[#NormalTok(")");],
[],
[#NormalTok("knitr");#SpecialCharTok("::");#FunctionTok("kable");#NormalTok("(provenance)");],));
#table(
  columns: (17.72%, 82.28%),
  align: (left,left,),
  table.header([item], [value],),
  table.hline(),
  [Date], [2026-11-29 00:02:44.091659],
  [Model SHA-256], [af45bad55dfc92f8d8f325a0fda9f176990f66fa46ede17daf8f823862df29eb],
  [Data SHA-256], [d06afe8685c3a1f1ac9130a13dc0773afd442e00afec41bb7e711442eb359130],
  [CmdStan], [2.39.0],
  [CmdStanR], [0.9.0],
  [R], [R version 4.6.1 (2026-06-24 ucrt)],
)



