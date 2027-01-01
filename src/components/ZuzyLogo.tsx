import React from "react";
export const ZuzyLogo: React.FC<{ size?: number; className?: string }> = ({ size = 40, className = "" }) => (
  <svg width={size} height={size} viewBox="0 0 512 512" fill="none" xmlns="http://www.w3.org/2000/svg" className={`rounded-[22%] shadow-lg shadow-[#FFD600]/15 shrink-0 ${className}`}>
    <rect width="512" height="512" rx="112" fill="#FFD600" />
    <path d="M 136 132 L 372 132 L 266 238 L 332 238 L 194 340 L 380 340 L 380 388 L 130 388 L 238 276 L 174 276 L 274 182 L 136 182 Z" fill="#0A0A0A" stroke="#0A0A0A" strokeWidth="26" strokeLinejoin="round" strokeLinecap="round" />
  </svg>
);
