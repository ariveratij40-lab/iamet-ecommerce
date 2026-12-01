'use client';

import Link from 'next/link';
import { useState } from 'react';
import { NeoButton } from '@ecom/ui';
import { CART_KEY, addItem, parseCart, type CartItem } from '../lib/cart';

interface Props {
  item: Omit<CartItem, 'quantity'>;
}

export function AddToCart({ item }: Props) {
  const [quantity, setQuantity] = useState(1);
  const [added, setAdded] = useState(false);

  const handleAdd = () => {
    const current = parseCart(window.localStorage.getItem(CART_KEY));
    window.localStorage.setItem(CART_KEY, JSON.stringify(addItem(current, { ...item, quantity })));
    window.dispatchEvent(new Event('ecom-cart-updated'));
    setAdded(true);
  };

  return (
    <div className="buy-box">
      <label className="qty">
        <span>Cantidad</span>
        <select
          value={quantity}
          onChange={(event) => {
            setQuantity(Number(event.target.value));
            setAdded(false);
          }}
        >
          {[1, 2, 3, 4, 5, 6, 8, 10].map((value) => (
            <option key={value} value={value}>
              {value}
            </option>
          ))}
        </select>
      </label>
      <NeoButton onClick={handleAdd}>Agregar al carrito</NeoButton>
      {added ? (
        <p className="ok">
          Agregado. <Link href="/carrito">Ver carrito</Link>
        </p>
      ) : null}
    </div>
  );
}
